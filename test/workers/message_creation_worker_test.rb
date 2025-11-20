require "test_helper"

class MessageCreationWorkerTest < ActiveSupport::TestCase
  def setup
    @app = Application.create!(name: "Test App")
    @chat = Chat.create!(token: @app.token, chat_number: 1, messages_count: 0)
    # Reset MessageSearchService state
    MessageSearchService.instance_variable_set(:@index_checked, nil)
    MessageSearchService.instance_variable_set(:@client, nil)
  end

  def teardown
    # Clean up after each test
    MessageSearchService.instance_variable_set(:@index_checked, nil)
    MessageSearchService.instance_variable_set(:@client, nil)
    Elasticsearch::Client.unstub(:new) if Elasticsearch::Client.respond_to?(:unstub)
  end

  test "processes message creation payload correctly" do
    payload = {
      "application_token" => @app.token,
      "chat_number" => 1,
      "message_number" => 1,
      "message_data" => "Test message"
    }

    # Mock Elasticsearch
    mock_client = mock()
    Elasticsearch::Client.stubs(:new).returns(mock_client)
    mock_indices = mock()
    mock_client.stubs(:indices).returns(mock_indices)
    mock_indices.stubs(:exists?).returns(true)
    mock_client.stubs(:index)

    MessageCreationWorker.process(payload)

    message = Message.find_by(chat_id: @chat.id, message_number: 1)
    assert_not_nil message
    assert_equal "Test message", message.message_data
    assert_equal 1, message.message_number
  end

  test "updates existing message if message_number already exists" do
    existing_message = Message.create!(
      chat_id: @chat.id,
      message_number: 1,
      message_data: "Old message"
    )

    payload = {
      "application_token" => @app.token,
      "chat_number" => 1,
      "message_number" => 1,
      "message_data" => "Updated message"
    }

    # Mock Elasticsearch
    mock_client = mock()
    Elasticsearch::Client.stubs(:new).returns(mock_client)
    mock_indices = mock()
    mock_client.stubs(:indices).returns(mock_indices)
    mock_indices.stubs(:exists?).returns(true)
    mock_client.stubs(:index)

    MessageCreationWorker.process(payload)

    existing_message.reload
    assert_equal "Updated message", existing_message.message_data
    assert_equal 1, Message.where(chat_id: @chat.id).count
  end

  test "indexes message in Elasticsearch after creation" do
    payload = {
      "application_token" => @app.token,
      "chat_number" => 1,
      "message_number" => 1,
      "message_data" => "Test message"
    }

    # Mock Elasticsearch client
    mock_client = mock()
    Elasticsearch::Client.stubs(:new).returns(mock_client)
    mock_indices = mock()
    mock_client.stubs(:indices).returns(mock_indices)
    mock_indices.stubs(:exists?).returns(true)
    mock_client.expects(:index).once

    # Stub webmock to allow Elasticsearch requests
    WebMock.stub_request(:head, /elasticsearch/).to_return(status: 200)

    MessageCreationWorker.process(payload)
  end

  test "raises error for missing application_token" do
    payload = {
      "application_token" => "",
      "chat_number" => 1,
      "message_number" => 1,
      "message_data" => "Test message"
    }

    assert_raises(ArgumentError, "Missing payload data") do
      MessageCreationWorker.process(payload)
    end
  end

  test "raises error for missing chat_number" do
    payload = {
      "application_token" => @app.token,
      "chat_number" => nil,
      "message_number" => 1,
      "message_data" => "Test message"
    }

    assert_raises(ArgumentError, "Missing payload data") do
      MessageCreationWorker.process(payload)
    end
  end

  test "raises error for missing message_data" do
    payload = {
      "application_token" => @app.token,
      "chat_number" => 1,
      "message_number" => 1,
      "message_data" => ""
    }

    assert_raises(ArgumentError, "Missing payload data") do
      MessageCreationWorker.process(payload)
    end
  end

  test "raises error for non-existent chat" do
    payload = {
      "application_token" => @app.token,
      "chat_number" => 999,
      "message_number" => 1,
      "message_data" => "Test message"
    }

    assert_raises(ActiveRecord::RecordNotFound) do
      MessageCreationWorker.process(payload)
    end
  end
end

