# frozen_string_literal: true

require "json"
require "fileutils"
require "digest"
require "rbconfig"

MODE = ENV.fetch("INSTRUMENTATION_MODE", "baseline")
MODES = %w[baseline notifications trace trace-native trace-line trace-notifications trace-prefix trace-cache trace-compact trace-optimized trace-optimized-notifications appmap-idle appmap otel-100 otel-10 otel-1]
abort "Unknown instrumentation mode" unless MODES.include?(MODE)
abort "Local test database only" unless ENV["RAILS_ENV"] == "test" &&
  ENV["DATABASE_URL"].to_s.empty? &&
  ENV.fetch("TESTBENCH_DB_HOST", "127.0.0.1") == "127.0.0.1" &&
  ENV.fetch("TESTBENCH_DB_PORT", "55432") == "55432" &&
  ENV.fetch("TESTBENCH_DB_USER", "testbench") == "testbench" &&
  ENV["TESTBENCH_PARALLEL_DB"].to_s.empty?

N = Integer(ENV.fetch("INSTRUMENTATION_ITERATIONS", "100"))
WARMUP = Integer(ENV.fetch("INSTRUMENTATION_WARMUP", "10"))
abort "Invalid iterations or warmup" unless (1..1000).cover?(N) && (0..100).cover?(WARMUP)
ROOT = File.expand_path("../..", __dir__)
ROOT_PREFIX = (ROOT + "/").freeze
TRACE_PREFIXES = [(ROOT_PREFIX + "app/").freeze, (__dir__ + "/").freeze].freeze
TRACE_OPT_MODES = %w[trace-prefix trace-cache trace-compact trace-optimized trace-optimized-notifications].freeze
TRACE_WITH_NOTIFICATIONS = %w[trace-notifications trace-optimized-notifications].freeze
OUT = File.expand_path(ENV.fetch("INSTRUMENTATION_OUTPUT"))
abort "Use a fresh output directory under tmp/instrumentation" unless OUT.start_with?(File.join(ROOT, "tmp/instrumentation/")) && !File.exist?(OUT)
FileUtils.mkdir_p(OUT)
CLOCK = Process::CLOCK_MONOTONIC
def now = Process.clock_gettime(CLOCK)
boot_started = now

if MODE.start_with?("appmap")
  ENV["APPMAP"] = "true"
  ENV["APPMAP_RECORD_REQUESTS"] = "false"
  ENV["APPMAP_RECORD_REMOTE"] = "false"
  ENV["APPMAP_RECORD_RSPEC"] = "false"
  require "appmap"
end

require_relative "../../config/application"
if MODE.start_with?("otel")
  ENV["OTEL_TRACES_EXPORTER"] = "none"
  ENV["OTEL_TRACES_SAMPLER"] = "parentbased_traceidratio"
  ENV["OTEL_TRACES_SAMPLER_ARG"] = (MODE.split("-").last.to_f / 100).to_s
  require "opentelemetry/sdk"
  require "opentelemetry/instrumentation/rack"
  require "opentelemetry/instrumentation/active_record"
  require "opentelemetry/instrumentation/pg"
  EXPORTER = OpenTelemetry::SDK::Trace::Export::InMemorySpanExporter.new
  OpenTelemetry::SDK.configure do |config|
    config.service_name = "testbench-instrumentation"
    config.add_span_processor(OpenTelemetry::SDK::Trace::Export::SimpleSpanProcessor.new(EXPORTER))
    config.use("OpenTelemetry::Instrumentation::Rack", use_rack_events: false)
    config.use("OpenTelemetry::Instrumentation::ActiveRecord")
    config.use("OpenTelemetry::Instrumentation::PG")
  end
  # Rack instrumentation exposes middleware arguments but does not install itself into Rails.
  # This explicit lab-only insertion keeps the default app unchanged.
  Rails.application.config.middleware.insert_before(0, *OpenTelemetry::Instrumentation::Rack::Instrumentation.instance.middleware_args)
  TRACER = OpenTelemetry.tracer_provider.tracer("testbench-instrumentation")
end
Rails.application.initialize!
abort "Unexpected database" unless ActiveRecord::Base.connection_db_config.database == "testbench_test"
require "rack/mock"
require_relative "workload"
WORKLOAD = RuntimeInstrumentation::Workload.new
BOOT_MS = (now - boot_started) * 1000

def capture
  result = nil
  events = []
  appmap = nil
  subscription = nil
  tracer = nil
  if MODE == "notifications" || TRACE_WITH_NOTIFICATIONS.include?(MODE)
    subscription = ActiveSupport::Notifications.monotonic_subscribe(/\A(?:sql\.active_record|process_action\.action_controller|render_.*\.action_view)\z/) do |name, start, finish, _id, _payload|
      events << {kind: "notification", name: name, elapsed_ms: (finish - start) * 1000}
    end
  end
  if MODE.start_with?("trace")
    kinds = [:call, :return, :raise]
    kinds += [:c_call, :c_return] if MODE == "trace-native"
    kinds += [:line] if MODE == "trace-line"
    optimized = TRACE_OPT_MODES.include?(MODE)
    cached = %w[trace-cache trace-optimized trace-optimized-notifications].include?(MODE)
    compact = %w[trace-compact trace-optimized trace-optimized-notifications].include?(MODE)
    # The cache belongs to one recording, not the process; bound retained paths.
    path_cache = {}
    tracer = TracePoint.new(*kinds) do |tp|
      path = tp.path
      next unless path
      if cached
        included = path_cache.fetch(path) do
          decision = path.start_with?(*TRACE_PREFIXES)
          path_cache[path] = decision if path_cache.size < 2048
          decision
        end
      elsif optimized && MODE != "trace-compact"
        included = path.start_with?(*TRACE_PREFIXES)
      else
        included = path.start_with?(ROOT + "/app/") || path.start_with?(__dir__ + "/")
      end
      next unless included

      if compact
        events << [tp.event, tp.method_id, tp.defined_class, path, tp.lineno, now]
      else
        events << {kind: tp.event, method: tp.method_id, owner: tp.defined_class.to_s,
                   file: path.delete_prefix(optimized ? ROOT_PREFIX : ROOT + "/"), line: tp.lineno, time: now}
      end
    end
  end
  if MODE == "appmap"
    appmap = AppMap.record { result = WORKLOAD.execute }
    events = appmap.fetch("events") { appmap.fetch(:events) }
  elsif MODE.start_with?("otel")
    EXPORTER.reset
    TRACER.in_span("synthetic.crm.operation") { result = WORKLOAD.execute }
    events = EXPORTER.finished_spans.map do |span|
      {kind: "span", name: span.name, trace_id: span.hex_trace_id, span_id: span.hex_span_id,
       parent_span_id: span.parent_span_id.unpack1("H*"), start: span.start_timestamp, end: span.end_timestamp,
       db_span: (span.attributes || {}).keys.any? { |key| key.start_with?("db.") },
       http_span: (span.attributes || {}).keys.any? { |key| key.start_with?("http.") }}
    end
  elsif tracer
    tracer.enable(target_thread: Thread.current) { result = WORKLOAD.execute }
    # Normalize compact records after disabling the tracer. Serialization remains timed.
    if compact
      events.map! do |event|
        next event unless event.is_a?(Array)
        kind, method_name, owner, path, line, time = event
        {kind: kind, method: method_name, owner: owner.to_s,
         file: path.delete_prefix(ROOT_PREFIX), line: line, time: time}
      end
    end
  else
    result = WORKLOAD.execute
  end
  [result, events, appmap]
ensure
  ActiveSupport::Notifications.unsubscribe(subscription) if subscription
end

# Coverage is a diagnostic pass, separate from the timed samples.
# Only known synthetic identifiers are exported, never payloads or values.
def coverage_for(events)
  expected = %w[execute calculate double sql http]
  matched = {}
  span_names = []
  event_types = Hash.new(0)
  schema_keys = Hash.new(0)
  known_call_sequence = []
  events.each do |event|
    row = event.transform_keys(&:to_s)
    kind = row["kind"].to_s
    event_type = row["event"].to_s
    event_types[kind.empty? ? event_type : kind] += 1
    # Only schema keys are counted, never SQL text, headers or values.
    row.keys.each { |key| schema_keys[key] += 1 } if MODE == "appmap"
    owner = (row["owner"] || row["defined_class"]).to_s
    method_name = (row["method"] || row["method_id"]).to_s
    if owner == "RuntimeInstrumentation::Workload" &&
       (kind == "call" || event_type == "call") &&
       expected.first(3).include?(method_name)
      matched[method_name] = true
      known_call_sequence << method_name
    end
    if kind == "notification"
      matched["sql"] = true if row["name"] == "sql.active_record"
      matched["http"] = true if row["name"] == "process_action.action_controller"
    elsif kind == "span"
      name = row["name"].to_s
      # Keep only the synthetic root name; classify library span names rather than exporting SQL.
      span_names << (name == "synthetic.crm.operation" ? "synthetic.crm.operation" : "library_span")
      matched["sql"] = true if row["db_span"]
      matched["http"] = true if row["http_span"]
    elsif event_type == "call"
      matched["sql"] = true if row["sql_query"].is_a?(Hash)
      matched["http"] = true if row["http_server_request"].is_a?(Hash)
    end
  end
  {expected: expected, observed: expected.select { |key| matched[key] },
   missing: expected.reject { |key| matched[key] }, span_categories: span_names.tally,
   event_types: event_types, schema_keys: schema_keys, known_call_sequence: known_call_sequence}
end

# Regression guard for AppMap's in-memory Symbol-valued event type.
# The wire format converts it to a String; both representations must work.
[ :call, "call" ].each do |event_type|
  fixture = [
    {event: event_type, defined_class: "RuntimeInstrumentation::Workload", method_id: "execute"},
    {event: event_type, sql_query: {}},
    {event: event_type, http_server_request: {}}
  ]
  abort "AppMap coverage normalization regression" unless coverage_for(fixture)[:observed] == %w[execute sql http]
end

def percentile(sorted, fraction)
  sorted[[(sorted.size * fraction).ceil - 1, 0].max]
end

# Every mode must execute the identical operation and return the identical result.
expected = WORKLOAD.execute
WARMUP.times do
  result, = capture
  abort "Warmup correctness mismatch" unless result == expected
end
GC.start
gc_before = GC.stat
cpu_before = Process.times
samples = []
counts = []
bytes = []
sample_file = nil
N.times do |i|
  started = now
  result, events, appmap = capture
  encoded = JSON.generate(appmap || events)
  samples << (now - started) * 1000
  abort "Operation correctness mismatch" unless result == expected
  counts << events.size
  bytes << encoded.bytesize
  if sample_file.nil? && !events.empty?
    sample_file = appmap ? "sample.appmap.json" : "sample.events.json"
    File.write(File.join(OUT, sample_file), encoded)
  end
end
cpu_after = Process.times
gc_after = GC.stat
rss_kib = File.read("/proc/self/status")[/^VmHWM:\s+(\d+) kB/, 1]&.to_i if File.exist?("/proc/self/status")
# Repeat outside the measured region: sampling lanes may legitimately return no spans.
coverage_samples = MODE.start_with?("otel-") && MODE != "otel-100" ? 100 : 1
coverage_events = []
coverage_samples.times do
  diagnostic_result, diagnostic_events, = capture
  abort "Diagnostic correctness mismatch" unless diagnostic_result == expected
  coverage_events.concat(diagnostic_events)
end
coverage = coverage_for(coverage_events).merge(operations: coverage_samples)
if MODE.start_with?("trace")
  abort "TracePoint missed expected Ruby calls" unless (%w[execute calculate double] - coverage[:observed]).empty?
  abort "TracePoint call sequence changed" unless coverage[:known_call_sequence] == %w[execute calculate double]
end
if MODE == "notifications" || TRACE_WITH_NOTIFICATIONS.include?(MODE)
  abort "Notifications missed SQL or controller event" unless (%w[sql http] - coverage[:observed]).empty?
end
if MODE == "otel-100"
  abort "OTel missed SQL or HTTP span" unless (%w[sql http] - coverage[:observed]).empty?
end
sorted = samples.sort
report = {
  mode: MODE, ruby: RUBY_DESCRIPTION, rails: Rails.version, yjit: defined?(RubyVM::YJIT) && RubyVM::YJIT.enabled?,
  revision: ENV["GITHUB_SHA"] || `git rev-parse HEAD`.strip,
  iterations: N, warmup: WARMUP, boot_ms: BOOT_MS,
  latency_ms: {p50: percentile(sorted, 0.50), p95: percentile(sorted, 0.95), p99: percentile(sorted, 0.99)},
  operation_ms: samples, sequential_operations_per_second: N * 1000 / samples.sum,
  cpu_seconds: (cpu_after.utime + cpu_after.stime) - (cpu_before.utime + cpu_before.stime),
  allocated_objects: gc_after[:total_allocated_objects] - gc_before[:total_allocated_objects],
  gc_count: gc_after[:count] - gc_before[:count],
  gc_time_ms: gc_after[:time] && gc_before[:time] ? gc_after[:time] - gc_before[:time] : nil,
  peak_rss_kib_linux: rss_kib,
  events_per_operation: counts.sum.to_f / N, recorded_operations: counts.count(&:positive?),
  serialized_bytes_per_operation: bytes.sum.to_f / N, result_sha256: Digest::SHA256.hexdigest(JSON.generate(expected)),
  coverage: coverage, sample_file: sample_file, gems: Gem.loaded_specs.transform_values { |spec| spec.version.to_s }
}
abort "Expected telemetry is missing" if (MODE.start_with?("trace") || %w[notifications appmap otel-100].include?(MODE)) && counts.sum.zero?
File.write(File.join(OUT, "report.json"), JSON.pretty_generate(report))
puts JSON.generate(report.reject { |key, _| %i[operation_ms gems].include?(key) })
