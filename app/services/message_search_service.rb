class MessageSearchService
  INDEX_NAME = 'messages'.freeze

  class << self
    def index_message(message)
      ensure_index!

      client.index(
        index: INDEX_NAME,
        id: message.id,
        body: {
          id: message.id,
          message_data: message.message_data,
          message_number: message.message_number,
          chat_id: message.chat_id
        }
      )
    end

    def search(chat_id:, text_partial:)
      ensure_index!

      response = client.search(
        index: INDEX_NAME,
        body: {
          query: {
            bool: {
              must: [
                { term: { chat_id: chat_id.to_i } },
                {
                  match_phrase_prefix: {
                    message_data: {
                      query: text_partial
                    }
                  }
                }
              ]
            }
          }
        }
      )

      response.dig('hits', 'hits')&.map do |hit|
        source = hit['_source']
        {
          'message_data' => source['message_data'],
          'message_number' => source['message_number']
        }
      end || []
    rescue Elasticsearch::Transport::Transport::Errors::NotFound
      []
    end

    private

    def ensure_index!
      return if @index_checked

      unless client.indices.exists?(index: INDEX_NAME)
        client.indices.create(
          index: INDEX_NAME,
          body: {
            mappings: {
              properties: {
                id: { type: 'long' },
                chat_id: { type: 'long' },
                message_number: { type: 'long' },
                message_data: { type: 'text' }
              }
            }
          }
        )
      end

      @index_checked = true
    end

    def client
      @client ||= Elasticsearch::Client.new(
        url: ENV['ELASTICSEARCH_URL'] || 'http://localhost:9200'
      )
    end
  end
end

