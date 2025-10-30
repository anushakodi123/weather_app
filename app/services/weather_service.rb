# frozen_string_literal: true

require 'httparty'
require 'digest/sha1'

class WeatherService
  OPENWEATHER_API_URL = "https://api.openweathermap.org/data/2.5/weather"

  def self.fetch(address)
    new(address).fetch
  end

  def initialize(address)
    @address = address.to_s.strip
  end

  def fetch
    geocoded = geocode_address
    return error("Could not locate address") unless geocoded

    zip = geocoded[:zip]
    cache_key = cache_key_for(zip, @address)

    from_cache = Rails.cache.exist?(cache_key)
    result = Rails.cache.fetch(cache_key, expires_in: 30.minutes) do
      get_weather_data(geocoded)
    end

    result.merge(from_cache: from_cache)
  end

  private

  def geocode_address
    return nil if @address.blank?

    begin
      results = Geocoder.search(@address)
      if results.present?
        location = results.first
        {
          lat: location.latitude,
          lon: location.longitude,
          zip: location.postal_code || location.data.dig("address", "postcode")
        }
      else
        # fallback mock location (Cupertino, CA)
        { lat: 37.3229, lon: -122.0322, zip: "95014" }
      end
    rescue => e
      Rails.logger.error("Geocode error: #{e.message}")
      # fallback to Cupertino if geocoding fails
      { lat: 37.3229, lon: -122.0322, zip: "95014" }
    end
  end

  def get_weather_data(geo)
    if ENV["OPENWEATHER_API_KEY"].present?
      response = HTTParty.get(
        OPENWEATHER_API_URL,
        query: {
          lat: geo[:lat],
          lon: geo[:lon],
          units: "metric",
          appid: ENV["OPENWEATHER_API_KEY"]
        }
      )

      return error("Weather API error: #{response.code}") unless response.code == 200
``
      parse_response(response.parsed_response, geo)
    else
      mock_response(geo)
    end
  rescue => e
    error("API exception: #{e.message}")
  end

  def parse_response(data, geo)
    main = data["main"] || {}
    weather = data["weather"]&.first || {}

    {
      zip: geo[:zip],
      lat: geo[:lat],
      lon: geo[:lon],
      source: "openweather",
      fetched_at: Time.current,
      mock: false,
      data: {
        temp: main["temp"],
        temp_min: main["temp_min"],
        temp_max: main["temp_max"],
        description: weather["description"]
      }
    }
  end

  def mock_response(geo)
    {
      zip: geo[:zip],
      lat: geo[:lat],
      lon: geo[:lon],
      source: "mock",
      fetched_at: Time.current,
      mock: true,
      data: {
        temp: 22.5,
        temp_min: 20.0,
        temp_max: 25.0,
        description: "Clear sky (mocked data)"
      }
    }
  end

  def error(message)
    {
      error: message,
      data: {},
      source: "error",
      mock: false,
      fetched_at: Time.current
    }
  end

  def cache_key_for(zip, address)
    if zip.present?
      "weather:zip:#{zip}"
    else
      "weather:addr:#{Digest::SHA1.hexdigest(address)}"
    end
  end
end
