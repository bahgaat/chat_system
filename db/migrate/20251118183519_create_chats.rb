class CreateChats < ActiveRecord::Migration[8.1]
  def change
    create_table :chats do |t|
      t.string :token, null: false
      t.bigint :chat_number, null: false
      t.bigint :messages_count, null: false, default: 0

      t.timestamps
    end

    add_foreign_key :chats, :applications, column: :token, primary_key: :token
    add_index :chats, [ :token, :chat_number ], unique: true, name: 'idx_token_chat_number'
  end
end
