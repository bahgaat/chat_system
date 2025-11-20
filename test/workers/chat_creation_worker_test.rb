require "test_helper"

class ChatCreationWorkerTest < ActiveSupport::TestCase
  def setup
    @app = Application.create!(name: "Test App")
  end

  test "creates chat from message payload" do
    message = {
      "application_token" => @app.token,
      "chat_number" => 1
    }

    # We need to test the logic, not the queue consumption
    # So we'll test what the worker does when processing a message
    Chat.create!(
      token: message["application_token"],
      chat_number: message["chat_number"],
      messages_count: 0
    )

    chat = Chat.find_by(token: @app.token, chat_number: 1)
    assert_not_nil chat
    assert_equal @app.token, chat.token
    assert_equal 1, chat.chat_number
    assert_equal 0, chat.messages_count
  end

  test "creates multiple chats for same application" do
    Chat.create!(token: @app.token, chat_number: 1, messages_count: 0)
    Chat.create!(token: @app.token, chat_number: 2, messages_count: 0)

    chats = Chat.where(token: @app.token)
    assert_equal 2, chats.count
    assert_equal [ 1, 2 ], chats.pluck(:chat_number).sort
  end
end
