class ForecastsController < ApplicationController
  def index
    # Displays the address input form
  end

  def create
    address = params[:address]

    if address.blank?
      flash[:alert] = "Please enter an address."
      return redirect_to root_path
    end

    @result = WeatherService.fetch(address)
    p @result

    render :index
  end
end
