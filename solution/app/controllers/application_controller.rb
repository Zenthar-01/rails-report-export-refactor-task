class ApplicationController < ActionController::API
  private

  # Existing authentication stub of the legacy app: the caller passes
  # X-User-Id and the user record determines the role. Kept as-is;
  # the refactor must not change who may export reports.
  def current_user
    @current_user ||= User.find_by(id: request.headers["X-User-Id"])
  end

  def require_report_permission!
    return true if current_user&.can_export_reports?

    render json: { error: "forbidden" }, status: :forbidden
    false
  end
end
