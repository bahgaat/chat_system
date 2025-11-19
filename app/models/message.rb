class Message < ApplicationRecord
  belongs_to :chat, counter_cache: true

  validates :message_data, presence: true
  validates :message_number, presence: true,
                             numericality: { only_integer: true, greater_than: 0 },
                             uniqueness: { scope: :chat_id }
end

