Rails.application.configure do
  config.enable_reloading = false
  # Rails can enable YJIT at initialization; keep experiment arms explicit.
  if ENV["TESTBENCH_RUNTIME_REPORT"]
    config.yjit = ENV.fetch("TESTBENCH_YJIT_MODE") == "on"
  end
  config.eager_load = ENV["CI"].present?
  config.public_file_server.enabled = true
  config.consider_all_requests_local = true
  config.action_dispatch.show_exceptions = :rescuable
  config.action_controller.allow_forgery_protection = false
  config.active_storage.service = :test
  config.active_job.queue_adapter = :test
  config.action_mailer.delivery_method = :test
  config.active_support.deprecation = :stderr
end
