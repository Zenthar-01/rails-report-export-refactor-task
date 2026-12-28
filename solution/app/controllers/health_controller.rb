class HealthController < ApplicationController
  def show
    render json: { status: "ok", orders: Order.count }
  end
end
