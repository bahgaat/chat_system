module ConfigHelper
  class << self
    def get_env(key, fallback: nil)
      value = ENV[key]
      return value if value.present?

      if Rails.env.production?
        raise "Required environment variable #{key} is not set"
      end

      if fallback.present?
        Rails.logger.warn("Using fallback for #{key} in #{Rails.env} environment")
        fallback
      else
        raise "Required environment variable #{key} is not set and no fallback provided"
      end
    end

    def redis_url
      get_env('REDIS_URL', fallback: 'redis://localhost:6379/0')
    end

    def rabbitmq_url
      get_env('RABBITMQ_URL', fallback: 'amqp://guest:guest@localhost:5672')
    end

    def elasticsearch_url
      get_env('ELASTICSEARCH_URL', fallback: 'http://localhost:9200')
    end
  end
end

