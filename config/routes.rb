Rails.application.routes.draw do
  root "forecasts#index"

  match "forecasts", to: "forecasts#create", via: [:get, :post]
end
