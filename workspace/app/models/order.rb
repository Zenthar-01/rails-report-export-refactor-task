class Order < ApplicationRecord
  STATUSES = %w[paid refunded pending].freeze
  validates :customer, :status, presence: true
  validates :amount_cents, numericality: { only_integer: true }
  validates :status, inclusion: { in: STATUSES }
end
