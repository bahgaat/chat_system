namespace :counts do
  desc "Update chats_count and messages_count"
  task update: :environment do
    ActiveRecord::Base.transaction do
      # Update chats_count
      ActiveRecord::Base.connection.execute(<<-SQL)
        CREATE TEMPORARY TABLE new_chats_per_token AS
        SELECT token, MAX(chat_number) AS max_chat_number
        FROM chats
        GROUP BY token;
      SQL

      ActiveRecord::Base.connection.execute(<<-SQL)
        UPDATE applications a
        JOIN new_chats_per_token c ON a.token = c.token
        SET a.chats_count = c.max_chat_number;
      SQL

      ActiveRecord::Base.connection.execute("DROP TEMPORARY TABLE IF EXISTS new_chats_per_token;")

      # Update messages_count
      ActiveRecord::Base.connection.execute(<<-SQL)
        CREATE TEMPORARY TABLE new_messages_per_chat AS
        SELECT chat_id, MAX(message_number) AS max_message_number
        FROM messages
        GROUP BY chat_id;
      SQL

      ActiveRecord::Base.connection.execute(<<-SQL)
        UPDATE chats c
        JOIN new_messages_per_chat m ON c.id = m.chat_id
        SET c.messages_count = m.max_message_number;
      SQL

      ActiveRecord::Base.connection.execute("DROP TEMPORARY TABLE IF EXISTS new_messages_per_chat;")
    end

    puts "Counts updated successfully at #{Time.current}"
  end
end

