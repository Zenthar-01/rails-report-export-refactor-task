class ReportsController < ApplicationController
  # The legacy synchronous export is retired: generating thousands of
  # rows inside the request timed out. Clients use POST /report_exports.
  def sales
    return unless require_report_permission!

    render json: { error: "gone", hint: "POST /report_exports, then poll GET /report_exports/:id" },
           status: :gone
  end
end
