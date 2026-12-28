Rails.application.routes.draw do
  get "/health", to: "health#show"
  get "/reports/sales", to: "reports#sales"
end
