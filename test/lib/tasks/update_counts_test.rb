require "test_helper"
require "rake"

class UpdateCountsTaskTest < ActiveSupport::TestCase
  def setup
    Rake::Task.clear
    ChatSystem::Application.load_tasks
    Rake::Task["counts:update"].reenable
  end

  test "updates chats_count correctly" do
    app = Application.create!(name: "Test App")
    Chat.create!(token: app.token, chat_number: 1, messages_count: 0)
    Chat.create!(token: app.token, chat_number: 2, messages_count: 0)
    Chat.create!(token: app.token, chat_number: 3, messages_count: 0)

    Rake::Task["counts:update"].invoke

    app.reload
    assert_equal 3, app.chats_count
  end

  test "updates messages_count correctly" do
    app = Application.create!(name: "Test App")
    chat = Chat.create!(token: app.token, chat_number: 1, messages_count: 0)
    Message.create!(chat_id: chat.id, message_number: 1, message_data: "Message 1")
    Message.create!(chat_id: chat.id, message_number: 2, message_data: "Message 2")
    Message.create!(chat_id: chat.id, message_number: 5, message_data: "Message 5")

    Rake::Task["counts:update"].invoke

    chat.reload
    assert_equal 5, chat.messages_count
  end

  test "updates counts for multiple applications" do
    app1 = Application.create!(name: "App 1")
    app2 = Application.create!(name: "App 2")

    Chat.create!(token: app1.token, chat_number: 1, messages_count: 0)
    Chat.create!(token: app1.token, chat_number: 2, messages_count: 0)
    Chat.create!(token: app2.token, chat_number: 1, messages_count: 0)

    Rake::Task["counts:update"].invoke

    app1.reload
    app2.reload
    assert_equal 2, app1.chats_count
    assert_equal 1, app2.chats_count
  end

  test "updates counts for multiple chats" do
    app = Application.create!(name: "Test App")
    chat1 = Chat.create!(token: app.token, chat_number: 1, messages_count: 0)
    chat2 = Chat.create!(token: app.token, chat_number: 2, messages_count: 0)

    Message.create!(chat_id: chat1.id, message_number: 3, message_data: "Msg 3")
    Message.create!(chat_id: chat2.id, message_number: 7, message_data: "Msg 7")

    Rake::Task["counts:update"].invoke

    chat1.reload
    chat2.reload
    assert_equal 3, chat1.messages_count
    assert_equal 7, chat2.messages_count
  end

  test "handles applications with no chats" do
    app = Application.create!(name: "Test App")

    Rake::Task["counts:update"].invoke

    app.reload
    # chats_count should remain at 0 (or whatever default)
    assert_not_nil app.chats_count
  end

  test "handles chats with no messages" do
    app = Application.create!(name: "Test App")
    chat = Chat.create!(token: app.token, chat_number: 1, messages_count: 0)

    Rake::Task["counts:update"].invoke

    chat.reload
    # messages_count should remain at 0
    assert_equal 0, chat.messages_count
  end
end

