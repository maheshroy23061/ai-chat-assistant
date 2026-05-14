import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'message.dart';

class DBHelper {
  static Database? _db;

  static Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDB('chat.db');
    return _db!;
  }
static Future<void> clearAllMessages() async {
  final db = await database;
  await db.delete('messages');
}
  static Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        // Messages table
        await db.execute('''
          CREATE TABLE messages(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            text TEXT,
            sender TEXT,
            timestamp TEXT,
            session_id INTEGER DEFAULT 1
          )
        ''');

        // Chat sessions table
        await db.execute('''
          CREATE TABLE chat_sessions(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');

        // Insert default session
        await db.insert('chat_sessions', {
          'id': 1,
          'title': 'Default Chat',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        });
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // Add chat sessions table
          await db.execute('''
            CREATE TABLE chat_sessions(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )
          ''');

          // Add session_id column to messages
          await db.execute(
            'ALTER TABLE messages ADD COLUMN session_id INTEGER DEFAULT 1',
          );

          // Insert default session for existing messages
          await db.insert('chat_sessions', {
            'id': 1,
            'title': 'Default Chat',
            'created_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          });
        }
      },
    );
  }

  static Future<void> insertMessage(Message message) async {
    final db = await database;
    await db.insert('messages', {
      'text': message.text,
      'sender': message.sender,
      'timestamp': message.timestamp.toIso8601String(),
      'session_id': 1, // Default session for backward compatibility
    });
  }

  static Future<List<Message>> getMessages() async {
    try {
      final db = await database;
      final maps = await db.query('messages', orderBy: 'id ASC');

      return List.generate(maps.length, (i) {
        return Message(
          text: maps[i]['text'] as String,
          sender: maps[i]['sender'] as String,
          timestamp: DateTime.parse(maps[i]['timestamp'] as String),
        );
      });
    } catch (e) {
      print('Database error: $e');
      return []; // Return empty list on error
    }
  }

  static Future<void> clearMessages() async {
    final db = await database;
    await db.delete('messages');
  }

  // New methods for chat history functionality

  // Save current chat session
  static Future<int> saveCurrentSession(
    List<Message> messages,
    String title,
  ) async {
    final db = await database;

    // Create new session
    final sessionId = await db.insert('chat_sessions', {
      'title': title,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });

    // Save all messages for this session
    for (final message in messages) {
      await db.insert('messages', {
        'text': message.text,
        'sender': message.sender,
        'timestamp': message.timestamp.toIso8601String(),
        'session_id': sessionId,
      });
    }

    return sessionId;
  }

  // Get all chat sessions
  static Future<List<Map<String, dynamic>>> getChatSessions() async {
    final db = await database;
    return await db.query('chat_sessions', orderBy: 'updated_at DESC');
  }

  // Load messages for a specific session
  static Future<List<Message>> getMessagesForSession(int sessionId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'messages',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'timestamp ASC',
    );

    return List.generate(maps.length, (i) {
      return Message(
        text: maps[i]['text'],
        sender: maps[i]['sender'],
        timestamp: DateTime.parse(maps[i]['timestamp']),
      );
    });
  }

  // Delete a chat session
  static Future<void> deleteChatSession(int sessionId) async {
    final db = await database;
    await db.delete(
      'messages',
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
    await db.delete('chat_sessions', where: 'id = ?', whereArgs: [sessionId]);
  }
}
