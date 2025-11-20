require "test_helper"

class ChatServiceTest < ActiveSupport::TestCase
  def setup
    # Fakeredis automatically intercepts Redis.new
    # Just clear the fake Redis database
    redis = Redis.new
    redis.flushdb if redis.respond_to?(:flushdb)
  end

  test "generates chat number using Redis INCR" do
    token = "test_token"
    key = "application:#{token}:chat_number"

    # First call
    number1 = ChatService.generate_chat_number(token)
    assert_equal 1, number1

    # Second call
    number2 = ChatService.generate_chat_number(token)
    assert_equal 2, number2

    # Verify Redis value
    redis = Redis.new(url: ConfigHelper.redis_url)
    assert_equal "2", redis.get(key)
  end

  test "enqueues chat creation to RabbitMQ" do
    # Mock Bunny connection
    mock_channel = mock()
    mock_queue = mock()
    mock_connection = mock()

    Bunny.expects(:new).returns(mock_connection)
    mock_connection.expects(:start)
    mock_connection.expects(:create_channel).returns(mock_channel)
    mock_channel.expects(:queue).with("chat_creation_queue", durable: true).returns(mock_queue)
    mock_connection.expects(:close)

    mock_queue.expects(:publish).with(regexp_matches(/token/), persistent: true)

    ChatService.enqueue_chat_creation("token", 1)
  end
end

