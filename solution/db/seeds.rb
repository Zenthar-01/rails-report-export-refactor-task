# Synthetic seed data only. Deterministic: same data on every run.
rng = Random.new(42)

User.find_or_create_by!(id: 1) { |u| u.name = "Ada Admin"; u.role = "admin" }
User.find_or_create_by!(id: 2) { |u| u.name = "Ana Analyst"; u.role = "analyst" }
User.find_or_create_by!(id: 3) { |u| u.name = "Vic Viewer"; u.role = "viewer" }

if Order.count.zero?
  statuses = %w[paid paid paid refunded pending]
  rows = Array.new(3000) do |i|
    {
      customer: format("Customer-%03d", (i % 120) + 1),
      amount_cents: rng.rand(500..250_000),
      status: statuses[rng.rand(statuses.size)],
      created_on: Date.new(2026, 1, 1) + rng.rand(0..330),
      created_at: Time.utc(2026, 1, 1),
      updated_at: Time.utc(2026, 1, 1)
    }
  end
  Order.insert_all!(rows)
end
puts "Seeded #{User.count} users, #{Order.count} orders"
