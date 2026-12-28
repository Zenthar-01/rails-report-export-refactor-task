class ReportsController < ApplicationController
  # Legacy synchronous export: the whole CSV is generated inside the
  # web request. With thousands of orders this blocks for seconds and
  # times out behind the production proxy (2s limit).
  def sales
    return unless require_report_permission!

    csv = SalesReportCsv.call
    send_data csv, filename: "sales-report.csv", type: "text/csv"
  end
end
