require 'rails_helper'

RSpec.describe WeatherService do
  let(:address) { 'Cupertino, CA' }
  let(:geo_data) { { lat: 37.3229, lon: -122.0322, zip: '95014' } }

  describe '.fetch' do
    context 'when address is valid and geocoding works' do
      before do
        allow_any_instance_of(WeatherService).to receive(:geocode_address).and_return(geo_data)
        allow(Rails.cache).to receive(:exist?).and_return(false)
        allow(Rails.cache).to receive(:fetch).and_yield
        allow_any_instance_of(WeatherService).to receive(:get_weather_data).and_return({ zip: '95014', lat: 37.3229, lon: -122.0322, data: { temp: 22.5 }, source: 'mock', mock: true, fetched_at: Time.current })
      end

      it 'returns weather data for the address' do
        result = WeatherService.fetch(address)
        expect(result[:zip]).to eq('95014')
        expect(result[:lat]).to eq(37.3229)
        expect(result[:lon]).to eq(-122.0322)
        expect(result[:data][:temp]).to eq(22.5)
        expect(result[:source]).to eq('mock')
        expect(result[:mock]).to be true
        expect(result).to have_key(:from_cache)
      end
    end

    context 'when address is blank' do
      it 'returns an error' do
        result = WeatherService.fetch('')
        expect(result[:error]).to eq('Could not locate address')
        expect(result[:source]).to eq('error')
      end
    end

    context 'when geocoding fails' do
      before do
        allow_any_instance_of(WeatherService).to receive(:geocode_address).and_return(nil)
      end

      it 'returns an error' do
        result = WeatherService.fetch('invalid address')
        expect(result[:error]).to eq('Could not locate address')
        expect(result[:source]).to eq('error')
      end
    end

    context 'when weather API returns error' do
      before do
        allow_any_instance_of(WeatherService).to receive(:geocode_address).and_return(geo_data)
        allow(Rails.cache).to receive(:exist?).and_return(false)
        allow(Rails.cache).to receive(:fetch).and_yield
        allow_any_instance_of(WeatherService).to receive(:get_weather_data).and_return({ error: 'Weather API error: 401', data: {}, source: 'error', mock: false, fetched_at: Time.current })
      end

      it 'returns an error from the API' do
        result = WeatherService.fetch(address)
        expect(result[:error]).to match(/Weather API error/)
        expect(result[:source]).to eq('error')
      end
    end
  end

  describe '#cache_key_for' do
    it 'returns zip-based key if zip is present' do
      service = WeatherService.new(address)
      expect(service.send(:cache_key_for, '95014', address)).to eq('weather:zip:95014')
    end

    it 'returns address-based key if zip is blank' do
      service = WeatherService.new(address)
      expect(service.send(:cache_key_for, nil, address)).to match(/^weather:addr:/)
    end
  end
end
