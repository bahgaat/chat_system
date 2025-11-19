class Chat < ApplicationRecord
  belongs_to :application, foreign_key: :token, primary_key: :token
  has_many :messages, dependent: :destroy

  validates :token, presence: true
  validates :chat_number, presence: true, numericality: { only_integer: true, greater_than: 0 }
  validates :messages_count, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :chat_number, uniqueness: { scope: :token }
end

