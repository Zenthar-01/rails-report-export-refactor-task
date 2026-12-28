require "csv"

# Builds the sales report CSV. This is the legacy report builder:
# it enriches every row one by one (per-row tax/fee breakdown lookup),
# which is fine for a few hundred orders but blocks the web request
# for several seconds once the order table grows to thousands of rows.
class SalesReportCsv
  HEADER = %w[id customer amount_cents status created_on].freeze

  def self.call
    CSV.generate do |csv|
      csv << HEADER
      Order.order(:id).find_each(batch_size: 500) do |order|
        enrich_row(order) # legacy per-row enrichment, ~1ms per order
        csv << [order.id, order.customer, order.amount_cents, order.status, order.created_on.iso8601]
      end
    end
  end

  # Simulates the legacy per-row enrichment cost. In the original system
  # this was a per-order lookup; the delay keeps the reproduction
  # deterministic without any external service.
  def self.enrich_row(_order)
    sleep(0.001)
  end
  private_class_method :enrich_row
end
