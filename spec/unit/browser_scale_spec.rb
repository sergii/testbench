require "spec_helper"
require_relative "../../lib/testbench/browser_scale"

RSpec.describe Testbench::BrowserScale do
  let(:evidence) { (1..100).map { |i| { "id" => "case-#{i}", "worker_pid" => 42 } } }
  let(:samples) do
    [1,25,50,75,100].map do |i|
      { "ordinal" => i, "id" => "case-#{i}", "node_pid" => 42, "ruby_pid" => 7,
        "node_memory_kib" => { "VmRSS" => 100 + i, "VmHWM" => 200 + i },
        "ruby_memory_kib" => { "VmRSS" => 50 + i, "VmHWM" => 150 + i } }
    end
  end

  it "reports measured peak and quarter-window RSS" do
    result = described_class.validate_memory(100, samples, evidence)
    expect(result.fetch("node_memory_kib")).to include("peak_rss_kib" => 300, "last_rss_kib" => 200)
  end

  it "rejects missing observations" do
    expect { described_class.validate_memory(100, samples.drop(1), evidence) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "rejects worker restarts" do
    samples.last["node_pid"] = 43
    expect { described_class.validate_memory(100, samples, evidence) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "rejects impossible peak memory" do
    samples.last["node_memory_kib"]["VmHWM"] = 1
    expect { described_class.validate_memory(100, samples, evidence) }.to raise_error(Testbench::Benchmark::Error)
  end
  it "rejects decreasing HWM in normal mode but records it in forced GC mode" do
    samples.last["node_memory_kib"]["VmHWM"] = 250
    expect { described_class.validate_memory(100, samples, evidence) }.to raise_error(Testbench::Benchmark::Error, /Peak RSS went backwards/)
    result = described_class.validate_memory(100, samples, evidence, allow_hwm_decrease: true)
    expect(result.fetch("node_memory_kib")).to include(
      "peak_rss_kib" => 275, "hwm_monotonic" => false,
      "hwm_decreases" => [{"ordinal" => 100, "previous_kib" => 275, "current_kib" => 250}])
  end

  it "still rejects impossible RSS in forced GC mode" do
    samples.last["node_memory_kib"]["VmHWM"] = 1
    expect { described_class.validate_memory(100, samples, evidence, allow_hwm_decrease: true) }.to raise_error(Testbench::Benchmark::Error)
  end

  it "schedules initial, periodic, and terminal GC independently of memory samples" do
    expect(described_class.gc_ordinals(1000, 25).size).to eq(41)
    expect(described_class.gc_ordinals(1000, 250)).to eq([1, 250, 500, 750, 1000])
    expect(described_class.gc_ordinals(100, 1000)).to eq([1, 100])
    expect { described_class.gc_ordinals(1000, 30) }.to raise_error(Testbench::Benchmark::Error)
  end

  context "worker heap evidence" do
    before do
      samples.each do |sample|
        sample["worker_memory"] = {
          "pid" => 42, "rss" => 5000, "heapTotal" => 3000, "heapUsed" => 2000,
          "external" => 100, "arrayBuffers" => 50, "handles" => 3,
          "pending_requests" => 0, "active_fetches" => 0, "error_listeners" => 0,
          "has_document" => true, "confirm_armed" => false
        }
      end
    end

    it "reports heap and resource counters separately from proc RSS" do
      samples.last["worker_memory"]["heapUsed"] = 2500
      result = described_class.validate_worker_memory(samples)
      expect(result.fetch("heapUsed")).to include("first" => 2000, "last" => 2500)
      expect(result.fetch("pending_requests")).to include("max" => 0)
    end

    it "rejects a mismatched worker PID" do
      samples.last["worker_memory"]["pid"] = 43
      expect { described_class.validate_worker_memory(samples) }.to raise_error(Testbench::Benchmark::Error)
    end

    it "rejects missing metrics" do
      samples.last["worker_memory"].delete("arrayBuffers")
      expect { described_class.validate_worker_memory(samples) }.to raise_error(Testbench::Benchmark::Error)
    end

    it "rejects heap usage exceeding total heap" do
      samples.last["worker_memory"]["heapUsed"] = 4000
      expect { described_class.validate_worker_memory(samples) }.to raise_error(Testbench::Benchmark::Error)
    end
    context "post-reset evidence" do
      let(:reset_samples) do
        samples.map do |sample|
          sample.merge("worker_memory" => sample.fetch("worker_memory").merge(
            "has_document" => false, "handles" => 0, "heapUsed" => 1000))
        end
      end

      it "accepts matched clean reset observations" do
        result = described_class.validate_post_reset_memory(samples, reset_samples)
        expect(result.fetch("handles")).to include("max" => 0)
        expect(result.fetch("heapUsed")).to include("last" => 1000)
      end

      it "rejects missing or reordered reset observations" do
        expect { described_class.validate_post_reset_memory(samples, reset_samples.drop(1)) }.to raise_error(Testbench::Benchmark::Error)
        expect { described_class.validate_post_reset_memory(samples, reset_samples.reverse) }.to raise_error(Testbench::Benchmark::Error)
      end

      it "rejects a different worker" do
        reset_samples.last["node_pid"] = 43
        expect { described_class.validate_post_reset_memory(samples, reset_samples) }.to raise_error(Testbench::Benchmark::Error)
      end

      it "rejects a surviving document or tracked resource" do
        reset_samples.last["worker_memory"]["has_document"] = true
        expect { described_class.validate_post_reset_memory(samples, reset_samples) }.to raise_error(Testbench::Benchmark::Error)
        reset_samples.last["worker_memory"]["has_document"] = false
        reset_samples.last["worker_memory"]["handles"] = 1
        expect { described_class.validate_post_reset_memory(samples, reset_samples) }.to raise_error(Testbench::Benchmark::Error)
      end
      context "forced GC evidence" do
        let(:gc_samples) do
          reset_samples.map do |sample|
            sample.merge("worker_memory" => sample.fetch("worker_memory").merge(
              "gc_completed" => true, "heapUsed" => 500), "gc_command_seconds" => 0.01)
          end
        end

        it "accepts complete paired GC evidence" do
          expect(described_class.validate_gc_memory(reset_samples, gc_samples).fetch("heapUsed")).to include("last" => 500)
        end

        it "accepts only scheduled GC observations at a longer interval" do
          subset = gc_samples.select { |row| [1, 50, 100].include?(row.fetch("ordinal")) }
          expect(described_class.validate_gc_memory(reset_samples, subset, interval: 50).fetch("heapUsed")).to include("last" => 500)
          expect { described_class.validate_gc_memory(reset_samples, gc_samples, interval: 50) }.to raise_error(Testbench::Benchmark::Error)
          expect { described_class.validate_gc_memory(reset_samples, subset.drop(1), interval: 50) }.to raise_error(Testbench::Benchmark::Error)
        end

        it "rejects missing GC completion" do
          gc_samples.last["worker_memory"].delete("gc_completed")
          expect { described_class.validate_gc_memory(reset_samples, gc_samples) }.to raise_error(Testbench::Benchmark::Error)
        end

        it "rejects invalid GC timing" do
          gc_samples.last["gc_command_seconds"] = -1
          expect { described_class.validate_gc_memory(reset_samples, gc_samples) }.to raise_error(Testbench::Benchmark::Error)
        end

        it "rejects missing or mismatched GC observations" do
          expect { described_class.validate_gc_memory(reset_samples, gc_samples.drop(1)) }.to raise_error(Testbench::Benchmark::Error)
          gc_samples.last["id"] = "wrong"
          expect { described_class.validate_gc_memory(reset_samples, gc_samples) }.to raise_error(Testbench::Benchmark::Error)
        end
      end
    end
  end
end
