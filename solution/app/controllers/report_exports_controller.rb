class ReportExportsController < ApplicationController
  # POST /report_exports -> 202, generation happens in a background job.
  def create
    return unless require_report_permission!

    export = current_user.report_exports.create!(status: "pending")
    GenerateReportExportJob.perform_later(export.id)
    render json: { id: export.id, status: export.status }, status: :accepted
  end

  # GET /report_exports/:id -> status polling
  def show
    export = find_visible_export or return
    render json: { id: export.id, status: export.status }
  end

  # GET /report_exports/:id/download -> same CSV format as the legacy export
  def download
    export = find_visible_export or return
    unless export.status == "completed"
      render json: { error: "not_ready", status: export.status }, status: :conflict
      return
    end
    send_data export.csv_content, filename: "sales-report.csv", type: "text/csv"
  end

  private

  def find_visible_export
    export = ReportExport.find_by(id: params[:id])
    if export.nil?
      render json: { error: "not_found" }, status: :not_found
      return nil
    end
    unless current_user&.can_export_reports? && export.downloadable_by?(current_user)
      render json: { error: "forbidden" }, status: :forbidden
      return nil
    end
    export
  end
end
