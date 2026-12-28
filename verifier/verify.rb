# Verifier for the Rails report-export refactor task.
# Run from inside the app directory (workspace/ or solution/):
#   bin/rails db:prepare && bin/rails db:seed
#   bin/rails runner ../verifier/verify.rb
# Exit code 0 = all checks pass, 1 = at least one failure.
# On the initial workspace it must FAIL (synchronous export blocks,
# no async endpoints). On a correct solution it must PASS.
# Checks verify real behaviour (enqueue, status transitions, CSV
# content against the database, permissions), not implementation
# details, so different correct implementations can pass.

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
check("analyst POST /report_exports returns 202 within 1s (no sync generation)") do
  _, secs = timed { s.post "/report_exports", headers: { "X-User-Id" => analyst.id.to_s } }
  body = JSON.parse(s.body) rescue {}
  export_id = body["id"]
  [s.status == 202 && secs < 1.0 && !export_id.nil?,
   "status=#{s.status} elapsed=#{secs.round(3)}s id=#{export_id.inspect}"]
end

check("a background job was enqueued (real async, not fake)") do
  n = queue.enqueued_jobs.size
  [n >= 1, "enqueued_jobs=#{n}"]
end

check("export status is pending before job runs") do
  s.get "/report_exports/#{export_id}", headers: { "X-User-Id" => analyst.id.to_s }
  body = JSON.parse(s.body) rescue {}
  [s.status == 200 && body["status"] == "pending", "status=#{s.status} body=#{s.body[0, 120]}"]
end

check("download before completion is rejected (409)") do
  s.get "/report_exports/#{export_id}/download", headers: { "X-User-Id" => analyst.id.to_s }
  [s.status == 409, "status=#{s.status}"]
end

check("performing enqueued jobs completes the export") do
  queue.enqueued_jobs.each { |j| j[:job].perform_now(*j[:args]) }
  queue.enqueued_jobs.clear
  s.get "/report_exports/#{export_id}", headers: { "X-User-Id" => analyst.id.to_s }
  body = JSON.parse(s.body) rescue {}
  [body["status"] == "completed", "body=#{s.body[0, 120]}"]
end

csv_body = nil
check("owner can download completed CSV") do
  s.get "/report_exports/#{export_id}/download", headers: { "X-User-Id" => analyst.id.to_s }
  csv_body = s.body
  [s.status == 200 && s.headers["Content-Type"].to_s.include?("text/csv"),
   "status=#{s.status} content_type=#{s.headers['Content-Type']} bytes=#{csv_body.bytesize}"]
end

check("CSV format unchanged: exact header, one row per order, sorted by id") do
  rows = CSV.parse(csv_body.to_s)
  header_ok = rows.first == %w[id customer amount_cents status created_on]
  ids = rows[1..].map { |r| r[0].to_i }
  [header_ok && rows.size == Order.count + 1 && ids == ids.sort && ids.uniq.size == ids.size,
   "header=#{rows.first.inspect} rows=#{rows.size} orders=#{Order.count}"]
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

check("another analyst cannot download someone else's export (403)") do
  s.get "/report_exports/#{export_id}/download", headers: { "X-User-Id" => other_analyst.id.to_s }
  [s.status == 403, "status=#{s.status}"]
end

check("admin can download export (200)") do
  s.get "/report_exports/#{export_id}/download", headers: { "X-User-Id" => admin.id.to_s }
  [s.status == 200, "status=#{s.status}"]
end

check("anti-hardcode: new order appears in a fresh export") do
  marker = Order.create!(customer: "Verifier-Marker-#{Time.now.to_i}", amount_cents: 123_456,
                          status: "paid", created_on: Date.new(2026, 12, 1))
  s.post "/report_exports", headers: { "X-User-Id" => analyst.id.to_s }
  id2 = (JSON.parse(s.body) rescue {})["id"]
  queue.enqueued_jobs.each { |j| j[:job].perform_now(*j[:args]) }
  queue.enqueued_jobs.clear
  s.get "/report_exports/#{id2}/download", headers: { "X-User-Id" => analyst.id.to_s }
  rows = CSV.parse(s.body.to_s)
  found = rows.any? { |r| r[0].to_i == marker.id && r[1] == marker.customer && r[2].to_i == 123_456 }
  marker.destroy!
  [found && rows.size == Order.count + 2, "found=#{found} rows=#{rows.size}"]
end

check("legacy synchronous endpoint does not block >2s") do
  _, secs = timed { s.get "/reports/sales", headers: { "X-User-Id" => analyst.id.to_s } }
  [secs < 2.0, "status=#{s.status} elapsed=#{secs.round(3)}s"]
end

passed = $results.count { |_, ok, _| ok }
puts "== #{passed}/#{$results.size} checks passed =="
exit(passed == $results.size ? 0 : 1)
