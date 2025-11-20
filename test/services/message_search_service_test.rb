require "test_helper"

class MessageSearchServiceTest < ActiveSupport::TestCase
  def setup
    # Reset the instance variables so ensure_index! works
    MessageSearchService.instance_variable_set(:@index_checked, nil)
    MessageSearchService.instance_variable_set(:@client, nil)
    # Create a fresh mock client for each test
    @mock_client = mock()
    # Stub Elasticsearch::Client.new to return our mock
    Elasticsearch::Client.stubs(:new).returns(@mock_client)
  end

  def teardown
    # Clean up after each test
    MessageSearchService.instance_variable_set(:@index_checked, nil)
    MessageSearchService.instance_variable_set(:@client, nil)
    Elasticsearch::Client.unstub(:new)
  end

  test "indexes message in Elasticsearch" do
    message = Message.new(
      id: 1,
      chat_id: 1,
      message_number: 1,
      message_data: "Test message"
    )

    @mock_client.stubs(:indices).returns(mock(exists?: true))
    @mock_client.expects(:index).with(
      index: "messages",
      id: 1,
      body: {
        id: 1,
        message_data: "Test message",
        message_number: 1,
        chat_id: 1
      }
    )

    MessageSearchService.index_message(message)
  end

  test "creates index if it does not exist" do
    message = Message.new(
      id: 1,
      chat_id: 1,
      message_number: 1,
      message_data: "Test message"
    )

    mock_indices = mock()
    @mock_client.stubs(:indices).returns(mock_indices)
    mock_indices.expects(:exists?).with(index: "messages").returns(false)
    mock_indices.expects(:create).with(
      index: "messages",
      body: {
        mappings: {
          properties: {
            id: { type: "long" },
            chat_id: { type: "long" },
            message_number: { type: "long" },
            message_data: { type: "text" }
          }
        }
      }
    )

    @mock_client.expects(:index).with(
      index: "messages",
      id: 1,
      body: {
        id: 1,
        message_data: "Test message",
        message_number: 1,
        chat_id: 1
      }
    )

    MessageSearchService.index_message(message)
  end

  test "searches messages in Elasticsearch" do
    mock_response = {
      "hits" => {
        "hits" => [
          {
            "_source" => {
              "message_data" => "Hello world",
              "message_number" => 1
            }
          },
          {
            "_source" => {
              "message_data" => "Hello there",
              "message_number" => 2
            }
          }
        ]
      }
    }

    mock_indices = mock()
    @mock_client.stubs(:indices).returns(mock_indices)
    mock_indices.expects(:exists?).with(index: "messages").returns(true)

    @mock_client.expects(:search).with(
      index: "messages",
      body: {
        query: {
          bool: {
            must: [
              { term: { chat_id: 1 } },
              {
                match_phrase_prefix: {
                  message_data: {
                    query: "hello"
                  }
                }
              }
            ]
          }
        }
      }
    ).returns(mock_response)

    results = MessageSearchService.search(chat_id: 1, text_partial: "hello")

    assert_equal 2, results.length
    assert_equal "Hello world", results[0]["message_data"]
    assert_equal 1, results[0]["message_number"]
    assert_equal "Hello there", results[1]["message_data"]
    assert_equal 2, results[1]["message_number"]
  end

  test "returns empty array when index not found" do
    mock_indices = mock()
    @mock_client.stubs(:indices).returns(mock_indices)
    mock_indices.expects(:exists?).with(index: "messages").returns(true)

    # Create the error class structure if it doesn't exist
    unless defined?(Elasticsearch::Transport)
      Elasticsearch.const_set(:Transport, Module.new)
    end
    unless defined?(Elasticsearch::Transport::Transport)
      Elasticsearch::Transport.const_set(:Transport, Module.new)
    end
    unless defined?(Elasticsearch::Transport::Transport::Errors)
      Elasticsearch::Transport::Transport.const_set(:Errors, Module.new)
    end
    unless defined?(Elasticsearch::Transport::Transport::Errors::NotFound)
      Elasticsearch::Transport::Transport::Errors.const_set(:NotFound, Class.new(StandardError))
    end

    @mock_client.expects(:search).raises(Elasticsearch::Transport::Transport::Errors::NotFound.new("Not found"))

    results = MessageSearchService.search(chat_id: 1, text_partial: "hello")
    assert_equal [], results
  end

  test "returns empty array when no hits" do
    mock_response = { "hits" => { "hits" => [] } }

    mock_indices = mock()
    @mock_client.stubs(:indices).returns(mock_indices)
    mock_indices.expects(:exists?).with(index: "messages").returns(true)

    @mock_client.expects(:search).returns(mock_response)

    results = MessageSearchService.search(chat_id: 1, text_partial: "nonexistent")
    assert_equal [], results
  end
end

