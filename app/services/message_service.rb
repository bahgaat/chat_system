class MessageService
  QUEUE_NAME = 'message_creation_queue'

  def self.generate_message_number(application_token, chat_number)
    redis = Redis.new(url: ConfigHelper.redis_url)
    redis.incr(redis_key(application_token, chat_number))
  end

  def self.enqueue_message_creation(application_token:, chat_number:, message_number:, message_data:)
    connection = Bunny.new(ConfigHelper.rabbitmq_url)
    connection.start

    channel = connection.create_channel
    queue = channel.queue(QUEUE_NAME, durable: true)

    payload = {
      application_token: application_token,
      chat_number: chat_number,
      message_number: message_number,
      message_data: message_data
    }.to_json

    queue.publish(payload, persistent: true)
  ensure
    connection.close if connection&.open?
  end

  def self.redis_key(application_token, chat_number)
    "application:#{application_token}:chat:#{chat_number}:message_number"
  end
end

