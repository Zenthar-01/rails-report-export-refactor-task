class ReportExport < ApplicationRecord
  STATUSES = %w[pending processing completed failed].freeze
  belongs_to :user
  validates :status, inclusion: { in: STATUSES }

  def downloadable_by?(viewer)
    return false if viewer.nil?
    viewer.role == "admin" || viewer.id == user_id
  end
end
