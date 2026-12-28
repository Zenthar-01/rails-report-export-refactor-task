# Generates the sales report CSV outside the web request.
# Reuses the exact legacy builder, so the exported format is unchanged.
class GenerateReportExportJob < ApplicationJob
  queue_as :default

  def perform(report_export_id)
    export = ReportExport.find(report_export_id)
    export.update!(status: "processing")
    export.update!(csv_content: SalesReportCsv.call, status: "completed")
  rescue StandardError => e
    export&.update(status: "failed", error_message: e.message)
    raise
  end
end
