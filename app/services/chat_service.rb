class ChatService
  QUEUE_NAME = 'chat_creation_queue'

  def self.generate_chat_number(application_token)
    redis = Redis.new(url: ConfigHelper.redis_url)
    redis.incr("application:#{application_token}:chat_number")
  end

  def self.enqueue_chat_creation(application_token, chat_number)
    connection = Bunny.new(ConfigHelper.rabbitmq_url)
    connection.start

    channel = connection.create_channel
    queue = channel.queue(QUEUE_NAME, durable: true)

    message = {
      application_token: application_token,
      chat_number: chat_number
    }.to_json

    queue.publish(message, persistent: true)
    connection.close
  end
end

