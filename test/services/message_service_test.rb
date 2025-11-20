require "test_helper"

class MessageServiceTest < ActiveSupport::TestCase
  def setup
    # Fakeredis automatically intercepts Redis.new
    # Just clear the fake Redis database
    redis = Redis.new
    redis.flushdb if redis.respond_to?(:flushdb)
  end

  test "generates message number using Redis INCR" do
    token = "test_token"
    chat_number = 1
    key = MessageService.redis_key(token, chat_number)

    # First call
    number1 = MessageService.generate_message_number(token, chat_number)
    assert_equal 1, number1

    # Second call
    number2 = MessageService.generate_message_number(token, chat_number)
    assert_equal 2, number2

    # Verify Redis value
    redis = Redis.new(url: ConfigHelper.redis_url)
    assert_equal "2", redis.get(key)
  end

  test "redis_key generates correct key format" do
    key = MessageService.redis_key("app_token", 5)
    assert_equal "application:app_token:chat:5:message_number", key
  end

  test "enqueues message to RabbitMQ" do
    # Mock Bunny connection
    mock_channel = mock()
    mock_queue = mock()
    mock_connection = mock()

    Bunny.expects(:new).returns(mock_connection)
    mock_connection.expects(:start)
    mock_connection.expects(:create_channel).returns(mock_channel)
    mock_channel.expects(:queue).with("message_creation_queue", durable: true).returns(mock_queue)
    mock_connection.expects(:open?).returns(true)
    mock_connection.expects(:close)

    mock_queue.expects(:publish).with(regexp_matches(/token/), persistent: true)

    MessageService.enqueue_message_creation(
      application_token: "token",
      chat_number: 1,
      message_number: 1,
      message_data: "test"
    )
  end

  test "enqueue_message_creation closes connection even on error" do
    mock_connection = mock()
    Bunny.expects(:new).returns(mock_connection)
    mock_connection.expects(:start)
    mock_connection.expects(:create_channel).raises(StandardError.new("Connection error"))
    mock_connection.expects(:open?).returns(true)
    mock_connection.expects(:close)

    assert_raises(StandardError) do
      MessageService.enqueue_message_creation(
        application_token: "token",
        chat_number: 1,
        message_number: 1,
        message_data: "test"
      )
    end
  end
end

