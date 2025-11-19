class ChatCreationWorker
  QUEUE_NAME = 'chat_creation_queue'
  MAX_RETRIES = 5
  RETRY_DELAY = 2

  def self.start
    connection = establish_connection_with_retry

    channel = connection.create_channel
    queue = channel.queue(QUEUE_NAME, durable: true)

    puts " [*] Waiting for messages in #{QUEUE_NAME}. To exit press CTRL+C"

    queue.subscribe(block: true, manual_ack: true) do |delivery_info, _properties, body|
      begin
        message = JSON.parse(body)
        application_token = message['application_token']
        chat_number = message['chat_number']

        # Insert into Chat table
        Chat.create!(
          token: application_token,
          chat_number: chat_number,
          messages_count: 0
        )

        puts " [x] Created chat #{chat_number} for application #{application_token}"
        channel.ack(delivery_info.delivery_tag)
      rescue StandardError => e
        puts " [x] Error processing message: #{e.message}"
        puts e.backtrace
        channel.nack(delivery_info.delivery_tag, false, true) # Requeue on error
      end
    end
  rescue Interrupt => _
    connection.close
    puts "\n [*] Worker stopped"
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

