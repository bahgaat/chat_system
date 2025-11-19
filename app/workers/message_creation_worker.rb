class MessageCreationWorker
  QUEUE_NAME = 'message_creation_queue'.freeze
  MAX_RETRIES = 5
  RETRY_DELAY = 2

  def self.start
    connection = establish_connection_with_retry

    channel = connection.create_channel
    queue = channel.queue(QUEUE_NAME, durable: true)

    puts " [*] Waiting for messages in #{QUEUE_NAME}. To exit press CTRL+C"

    queue.subscribe(block: true, manual_ack: true) do |delivery_info, _properties, body|
      begin
        payload = JSON.parse(body)
        process(payload)
        channel.ack(delivery_info.delivery_tag)
      rescue StandardError => e
        puts " [x] Error processing message: #{e.message}"
        puts e.backtrace
        channel.nack(delivery_info.delivery_tag, false, true)
      end
    end
  rescue Interrupt => _
    connection.close if connection
    puts "\n [*] Worker stopped"
  end

  def self.process(payload)
    application_token = payload['application_token']
    chat_number = payload['chat_number']
    message_number = payload['message_number']
    message_data = payload['message_data']

    raise ArgumentError, 'Missing payload data' if [application_token, chat_number, message_number, message_data].any?(&:blank?)

    chat = Chat.find_by!(token: application_token, chat_number: chat_number)
    message = chat.messages.find_or_initialize_by(message_number: message_number)
    message.message_data = message_data
    message.save!

    MessageSearchService.index_message(message)
  end

  def self.establish_connection_with_retry
    attempts = 0

    begin
      connection = Bunny.new(ENV['RABBITMQ_URL'] || 'amqp://guest:guest@localhost:5672')
      connection.start
      connection
    rescue Bunny::TCPConnectionFailedForAllHosts, Bunny::HostListDepleted, Bunny::TCPConnectionFailed => e
      attempts += 1
      if attempts <= MAX_RETRIES
        sleep_time = RETRY_DELAY * attempts
        puts " [x] RabbitMQ not ready (#{e.message}). Retrying in #{sleep_time}s (attempt #{attempts}/#{MAX_RETRIES})"
        sleep(sleep_time)
        retry
      end

      puts " [x] Failed to connect to RabbitMQ after #{MAX_RETRIES} attempts"
      raise
    end
  end
end

