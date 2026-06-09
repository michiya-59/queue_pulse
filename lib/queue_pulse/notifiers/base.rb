# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module QueuePulse
  module Notifiers
    # Shared behaviour for notifiers. Subclasses implement #deliver(alerts).
    # HTTP helpers retry up to 2 times on timeout/non-2xx and apply timeouts so
    # a slow endpoint can't hang a check (Requirements US-6.6).
    class Base
      MAX_RETRIES = 2
      OPEN_TIMEOUT = 5
      READ_TIMEOUT = 5

      # @param alerts [Array<QueuePulse::Alert>]
      def deliver(_alerts)
        raise NotImplementedError
      end

      protected

      def logger
        QueuePulse.logger
      end

      def post_json(url, payload, headers: {})
        body = JSON.generate(payload)
        post(url, body: body, headers: { "Content-Type" => "application/json" }.merge(headers))
      end

      def post(url, body:, headers: {})
        uri = URI.parse(url)
        attempt = 0
        begin
          attempt += 1
          response = http_post(uri, body, headers)
          unless response.is_a?(Net::HTTPSuccess)
            raise QueuePulse::Error, "HTTP #{response.code} from #{uri.host}"
          end

          response
        rescue QueuePulse::Error, Timeout::Error, SystemCallError, SocketError, Net::HTTPBadResponse, OpenSSL::SSL::SSLError => e
          if attempt <= MAX_RETRIES
            sleep(retry_backoff(attempt))
            retry
          end
          raise QueuePulse::Error, "delivery to #{uri.host} failed after #{attempt} attempts: #{e.message}"
        end
      end

      # Overridable so tests can avoid real sleeping.
      def retry_backoff(attempt)
        0.5 * attempt
      end

      private

      def http_post(uri, body, headers)
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = uri.scheme == "https"
        http.open_timeout = OPEN_TIMEOUT
        http.read_timeout = READ_TIMEOUT

        request = Net::HTTP::Post.new(uri.request_uri)
        headers.each { |k, v| request[k] = v }
        request.body = body
        http.request(request)
      end
    end
  end
end
