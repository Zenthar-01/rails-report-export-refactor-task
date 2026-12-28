# Verifier for the Rails report-export refactor task.
# Run from inside the app directory (workspace/ or solution/):
#   bin/rails db:prepare && bin/rails db:seed
#   bin/rails runner ../verifier/verify.rb
# Exit code 0 = all checks pass, 1 = at least one failure.
# On the initial workspace it must FAIL (synchronous export blocks,
# no async endpoints). On a correct solution it must PASS.
# Checks verify real behaviour, not implementation details:
# - jobs are executed through ActiveJob deserialization, so passing
#   ActiveRecord objects (GlobalID), keyword arguments, symbols etc.
#   to perform_later all work;
# - fake async (generating the CSV inside the create request) fails:
#   the legacy builder must not run during POST and the stored CSV
#   must still be empty before the job runs;
# - "processing" is observed black-box first: while the job runs the
#   verifier polls GET /report_exports/:id from another session and
#   also queries it from inside the legacy builder; status writes
#   through any model class / write path (status=, update, update!,
#   update_columns, write_attribute) are recorded as a fallback, so
#   renaming the export model or using update_columns still passes;
# - generation failure is injected generically (the orders table is
#   temporarily renamed and the legacy builder is made to raise), so
#   a job using its own byte-identical builder still lands in
#   "failed", while a fake-async job that never generates (and so
#   never notices the failure) is caught completing instead;
# - the downloaded CSV is compared byte-for-byte against an
#   independently built expectation from the database.

require "csv"
require "json"

# Capture enqueued jobs instead of running them immediately.
ActiveJob::Base.queue_adapter = :test
queue = ActiveJob::Base.queue_adapter
queue.enqueued_jobs.clear if queue.respond_to?(:enqueued_jobs)

$results = []
def check(name)
  ok, detail = yield
  $results << [name, ok, detail]
  puts format("[%s] %s%s", ok ? "PASS" : "FAIL", name, detail ? " -- #{detail}" : "")
rescue StandardError => e
  $results << [name, false, "#{e.class}: #{e.message}"]
  puts format("[FAIL] %s -- %s: %s", name, e.class, e.message)
end

def session
  s = ActionDispatch::Integration::Session.new(Rails.application)
  s.host! "localhost" # dev-mode host authorization only allows localhost
  s
end

def timed
  t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  result = yield
  [result, Process.clock_gettime(Process::CLOCK_MONOTONIC) - t0]
end

# Execute captured jobs through ActiveJob's own deserialization, the
# same path a real queue worker takes. This accepts any argument
# types perform_later accepts (ids, AR objects, kwargs, symbols).
# While jobs run, if an export is being observed, poll its status
# endpoint from a separate session/thread so "processing" is seen
# through the public API regardless of how it is stored.
def perform_enqueued(queue)
  jobs = queue.enqueued_jobs.dup
  queue.enqueued_jobs.clear
  stop_polling = false
  poller = nil
  if $observe_export_id
    observed_id = $observe_export_id
    observed_user = $observe_user_id
    poller = Thread.new do
      poll_session = session
      until stop_polling
        begin
          poll_session.get "/report_exports/#{observed_id}",
                           headers: { "X-User-Id" => observed_user.to_s }
          status = (JSON.parse(poll_session.body) rescue {})["status"]
          $http_statuses_seen << status.to_s if status
        rescue StandardError
          # Transient read errors (e.g. SQLite busy) just retry.
        end
        sleep 0.01
      end
    end
  end
  begin
    jobs.each do |j|
      payload = j.select { |k, _| k.is_a?(String) }
      ActiveJob::Base.execute(payload)
    end
  ensure
    stop_polling = true
    poller&.join(5)
  end
  jobs.size
end

# Independently build the expected CSV bytes from the database,
# following the documented legacy format exactly.
def expected_csv_bytes
  CSV.generate do |csv|
    csv << %w[id customer amount_cents status created_on]
    Order.order(:id).find_each(batch_size: 500) do |o|
      csv << [o.id, o.customer, o.amount_cents, o.status, o.created_on.iso8601]
    end
  end
end

# --- Instrumentation (argument-transparent, model-agnostic) ---

$builder_calls = 0
$statuses_seen = []
$http_statuses_seen = []
$inject_builder_failure = false
$observe_export_id = nil
$observe_user_id = nil

# Query the status endpoint once, from inside the legacy builder,
# while generation is in flight.
$observe_http = lambda do
  if $observe_export_id && !$http_statuses_seen.include?("processing")
    begin
      observer = session
      observer.get "/report_exports/#{$observe_export_id}",
                   headers: { "X-User-Id" => $observe_user_id.to_s }
      status = (JSON.parse(observer.body) rescue {})["status"]
      $http_statuses_seen << status.to_s if status
    rescue StandardError
      # Observation is best-effort; polling/recorders are fallbacks.
    end
  end
end

# Count legacy-builder invocations so fake-async (generation inside
# the create request) is observable, inject builder failure on
# demand, and observe "processing" mid-generation. SalesReportCsv
# ships with the initial workspace; the wrapper forwards any
# signature a solution gives it (positional/keyword/block).
if defined?(SalesReportCsv)
  counter = Module.new do
    define_method(:call) do |*args, **kwargs, &block|
      $builder_calls += 1
      raise "verifier-injected builder failure" if $inject_builder_failure

      $observe_http.call
      super(*args, **kwargs, &block)
    end
  end
  SalesReportCsv.singleton_class.prepend(counter)
end

# Record status writes on every model (not just a hard-coded
# ReportExport) and through every common write path, as a fallback
# to the HTTP observation above. Attribute methods are defined
# before prepending so `super` in status= finds the generated
# setter; models without a status column get no status= recorder.
begin
  Rails.application.eager_load!
rescue StandardError
  # Fall through with whatever is already loaded.
end
record_status = ->(value) { $statuses_seen << value.to_s }
record_attrs = lambda do |attrs|
  if attrs.is_a?(Hash) && (attrs.key?(:status) || attrs.key?("status"))
    record_status.call(attrs[:status] || attrs["status"])
  end
end
status_recorder = Module.new do
  define_method(:status=) do |value|
    $statuses_seen << value.to_s
    super(value)
  end
end
persistence_recorder = Module.new do
  define_method(:update_columns) do |*args, **kwargs, &block|
    attrs = args.first.is_a?(Hash) ? args.first : kwargs
    $record_attrs.call(attrs)
    super(*args, **kwargs, &block)
  end
  define_method(:update) do |*args, **kwargs, &block|
    attrs = args.first.is_a?(Hash) ? args.first : kwargs
    $record_attrs.call(attrs)
    super(*args, **kwargs, &block)
  end
  define_method(:update!) do |*args, **kwargs, &block|
    attrs = args.first.is_a?(Hash) ? args.first : kwargs
    $record_attrs.call(attrs)
    super(*args, **kwargs, &block)
  end
  define_method(:update_attribute) do |*args, **kwargs, &block|
    $statuses_seen << args[1].to_s if args[0].to_s == "status"
    super(*args, **kwargs, &block)
  end
  define_method(:write_attribute) do |*args, **kwargs, &block|
    $statuses_seen << args[1].to_s if args[0].to_s == "status"
    super(*args, **kwargs, &block)
  end
end
$record_attrs = record_attrs
ActiveRecord::Base.descendants.each do |model|
  next if model.abstract_class?

  begin
    model.prepend(persistence_recorder)
  rescue StandardError
    # A model that cannot be instrumented is still covered by HTTP.
  end
  begin
    if model.table_exists? && model.column_names.include?("status")
      model.define_attribute_methods
      model.prepend(status_recorder)
    end
  rescue StandardError
    # No table / no status column: nothing to record here.
  end
end

admin = User.find_by(role: "admin")
analyst = User.find_by(role: "analyst")
viewer = User.find_by(role: "viewer")
other_analyst = User.find_or_create_by!(name: "Ollie Other") { |u| u.role = "analyst" }

check("seed data present (users + >=3000 orders)") do
  [admin && analyst && viewer && Order.count >= 3000, "orders=#{Order.count}"]
end

s = session
check("GET /health ok") do
  s.get "/health"
  [s.status == 200, "status=#{s.status}"]
end

check("viewer cannot create export (403)") do
  s.post "/report_exports", headers: { "X-User-Id" => viewer.id.to_s }
  [s.status == 403, "status=#{s.status}"]
end

check("unauthenticated cannot create export (403)") do
  s.post "/report_exports"
  [s.status == 403, "status=#{s.status}"]
end

export_id = nil
builder_calls_during_create = nil
check("analyst POST /report_exports returns 202 within 1s (no sync generation)") do
  before = $builder_calls
  _, secs = timed { s.post "/report_exports", headers: { "X-User-Id" => analyst.id.to_s } }
  builder_calls_during_create = $builder_calls - before
  body = JSON.parse(s.body) rescue {}
  export_id = body["id"]
  [s.status == 202 && secs < 1.0 && !export_id.nil?,
   "status=#{s.status} elapsed=#{secs.round(3)}s id=#{export_id.inspect}"]
end

check("a background job was enqueued (real async, not fake)") do
  n = queue.enqueued_jobs.size
  [n >= 1, "enqueued_jobs=#{n}"]
end

check("no generation inside create request (builder not called, CSV still empty)") do
  stored = nil
  export_model = ActiveRecord::Base.descendants.find do |model|
    !model.abstract_class? && model.table_name == "report_exports"
  rescue StandardError
    false
  end
  if export_model && export_id && export_model.exists?(export_id)
    rec = export_model.find(export_id)
    stored = rec.csv_content if rec.respond_to?(:csv_content)
  end
  [builder_calls_during_create == 0 && (stored.nil? || stored.empty?),
   "builder_calls_during_create=#{builder_calls_during_create.inspect} stored_csv_bytes=#{stored ? stored.bytesize : 'n/a'}"]
end

check("export status is pending before job runs") do
  s.get "/report_exports/#{export_id}", headers: { "X-User-Id" => analyst.id.to_s }
  body = JSON.parse(s.body) rescue {}
  [s.status == 200 && body["status"] == "pending", "status=#{s.status} body=#{s.body[0, 120]}"]
end

check("another analyst cannot read someone else's export status (403)") do
  s.get "/report_exports/#{export_id}", headers: { "X-User-Id" => other_analyst.id.to_s }
  [s.status == 403, "status=#{s.status}"]
end

check("unauthenticated cannot read export status (403)") do
  s.get "/report_exports/#{export_id}"
  [s.status == 403, "status=#{s.status}"]
end

check("download before completion is rejected (409)") do
  s.get "/report_exports/#{export_id}/download", headers: { "X-User-Id" => analyst.id.to_s }
  [s.status == 409, "status=#{s.status}"]
end

check("performing enqueued jobs completes the export (via processing)") do
  $statuses_seen.clear
  $http_statuses_seen.clear
  $observe_export_id = export_id
  $observe_user_id = analyst.id
  begin
    perform_enqueued(queue)
  ensure
    $observe_export_id = nil
    $observe_user_id = nil
  end
  s.get "/report_exports/#{export_id}", headers: { "X-User-Id" => analyst.id.to_s }
  body = JSON.parse(s.body) rescue {}
  seen = ($statuses_seen + $http_statuses_seen).uniq
  [body["status"] == "completed" && seen.include?("processing"),
   "body=#{s.body[0, 120]} statuses_seen=#{seen.inspect} http_statuses_seen=#{$http_statuses_seen.uniq.inspect}"]
end

csv_body = nil
check("owner can download completed CSV") do
  s.get "/report_exports/#{export_id}/download", headers: { "X-User-Id" => analyst.id.to_s }
  csv_body = s.body
  [s.status == 200 && s.headers["Content-Type"].to_s.include?("text/csv"),
   "status=#{s.status} content_type=#{s.headers['Content-Type']} bytes=#{csv_body.bytesize}"]
end

check("CSV is byte-for-byte identical to independently built expectation") do
  expected = expected_csv_bytes
  ok = csv_body.to_s.b == expected.b
  detail = "downloaded_bytes=#{csv_body.to_s.bytesize} expected_bytes=#{expected.bytesize}"
  unless ok
    a = csv_body.to_s.b
    b = expected.b
    idx = (0...[a.bytesize, b.bytesize].min).find { |i| a.getbyte(i) != b.getbyte(i) }
    detail += " first_diff_at=#{idx.inspect}"
  end
  [ok, detail]
end

check("CSV content matches database (sum + first/last row)") do
  rows = CSV.parse(csv_body.to_s)[1..]
  sum = rows.sum { |r| r[2].to_i }
  first = Order.order(:id).first
  last = Order.order(:id).last
  ok = sum == Order.sum(:amount_cents) &&
       rows.first == [first.id.to_s, first.customer, first.amount_cents.to_s, first.status, first.created_on.iso8601] &&
       rows.last == [last.id.to_s, last.customer, last.amount_cents.to_s, last.status, last.created_on.iso8601]
  [ok, "csv_sum=#{sum} db_sum=#{Order.sum(:amount_cents)}"]
end

check("viewer cannot download export (403)") do
  s.get "/report_exports/#{export_id}/download", headers: { "X-User-Id" => viewer.id.to_s }
  [s.status == 403, "status=#{s.status}"]
end

check("unauthenticated cannot download export (403)") do
  s.get "/report_exports/#{export_id}/download"
  [s.status == 403, "status=#{s.status}"]
end

check("another analyst cannot download someone else's export (403)") do
  s.get "/report_exports/#{export_id}/download", headers: { "X-User-Id" => other_analyst.id.to_s }
  [s.status == 403, "status=#{s.status}"]
end

check("admin can download export (200)") do
  s.get "/report_exports/#{export_id}/download", headers: { "X-User-Id" => admin.id.to_s }
  [s.status == 200, "status=#{s.status}"]
end

check("failed generation lands in failed status (not stuck/completed)") do
  s.post "/report_exports", headers: { "X-User-Id" => analyst.id.to_s }
  fid = (JSON.parse(s.body) rescue {})["id"]
  # Generic failure injection: make the legacy builder raise AND
  # make the orders data unreadable (table temporarily renamed),
  # so any builder -- legacy or a solution's own byte-identical
  # one -- fails. A fake-async job that never generates notices
  # neither and completes, which this check then rejects. The
  # table is always restored before the status is read back.
  connection = ActiveRecord::Base.connection
  renamed = false
  $inject_builder_failure = true
  begin
    begin
      connection.execute("ALTER TABLE orders RENAME TO orders_verifier_hidden")
      renamed = true
    rescue StandardError
      renamed = false # builder injection alone still applies
    end
    begin
      perform_enqueued(queue)
    rescue StandardError
      # Job may re-raise after recording failure; status is what matters.
    end
  ensure
    $inject_builder_failure = false
    if renamed
      connection.execute("ALTER TABLE orders_verifier_hidden RENAME TO orders")
    end
  end
  s.get "/report_exports/#{fid}", headers: { "X-User-Id" => analyst.id.to_s }
  body = JSON.parse(s.body) rescue {}
  [body["status"] == "failed",
   "status=#{body['status'].inspect} injection=#{renamed ? 'builder+orders-table' : 'builder-only'}"]
end

check("anti-hardcode: new order appears in a fresh export, byte-exact") do
  marker = Order.create!(customer: "Verifier-Marker-#{Time.now.to_i}", amount_cents: 123_456,
                          status: "paid", created_on: Date.new(2026, 12, 1))
  begin
    s.post "/report_exports", headers: { "X-User-Id" => analyst.id.to_s }
    id2 = (JSON.parse(s.body) rescue {})["id"]
    perform_enqueued(queue)
    s.get "/report_exports/#{id2}/download", headers: { "X-User-Id" => analyst.id.to_s }
    rows = CSV.parse(s.body.to_s)
    found = rows.any? { |r| r[0].to_i == marker.id && r[1] == marker.customer && r[2].to_i == 123_456 }
    byte_exact = s.body.to_s.b == expected_csv_bytes.b
    [found && byte_exact && rows.size == Order.count + 1,
     "found=#{found} byte_exact=#{byte_exact} rows=#{rows.size}"]
  ensure
    marker.destroy!
  end
end

check("legacy synchronous endpoint does not block >2s") do
  _, secs = timed { s.get "/reports/sales", headers: { "X-User-Id" => analyst.id.to_s } }
  [secs < 2.0, "status=#{s.status} elapsed=#{secs.round(3)}s"]
end

passed = $results.count { |_, ok, _| ok }
puts "== #{passed}/#{$results.size} checks passed =="
exit(passed == $results.size ? 0 : 1)
