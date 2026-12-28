Rails.application.routes.draw do
  get "/health", to: "health#show"
  get "/reports/sales", to: "reports#sales"
  post "/report_exports", to: "report_exports#create"
  get "/report_exports/:id", to: "report_exports#show"
  get "/report_exports/:id/download", to: "report_exports#download"
end
