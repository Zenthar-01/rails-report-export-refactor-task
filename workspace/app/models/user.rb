class User < ApplicationRecord
  ROLES = %w[admin analyst viewer].freeze
  validates :name, :role, presence: true
  validates :role, inclusion: { in: ROLES }

  def can_export_reports?
    %w[admin analyst].include?(role)
  end
end
