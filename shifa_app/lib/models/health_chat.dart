/// One message in the health assistant chat.
class ChatTurn {
  const ChatTurn({
    required this.fromUser,
    required this.text,
    this.emergency = false,
    this.demo = false,
  });

  final bool fromUser;
  final String text;

  /// The assistant spotted an emergency and answered with the "call 101" card.
  final bool emergency;

  /// The assistant is not connected to a real model, so this is a fixed demo reply.
  final bool demo;
}

/// What the server answered to one chat message.
class HealthChatReply {
  const HealthChatReply({
    required this.reply,
    required this.emergency,
    required this.demo,
    required this.refused,
  });

  final String reply;
  final bool emergency;
  final bool demo;
  final bool refused;

  factory HealthChatReply.fromJson(Map<String, dynamic> json) =>
      HealthChatReply(
        reply: json['reply'] as String? ?? '',
        emergency: json['emergency'] == true,
        demo: json['demo'] == true,
        refused: json['refused'] == true,
      );

  ChatTurn toTurn() =>
      ChatTurn(fromUser: false, text: reply, emergency: emergency, demo: demo);
}

/// Whether the real model is connected, and the limits the server applies.
class HealthAssistantStatus {
  const HealthAssistantStatus({
    required this.provider,
    this.mealProvider = 'demo',
    this.prescriptionProvider = 'demo',
    required this.dailyLimit,
    required this.maxMessageLength,
  });

  final String provider;

  /// The meal assistant can be in demo mode on its own (it needs a model that reads photos).
  final String mealProvider;
  final String prescriptionProvider;
  final int dailyLimit;
  final int maxMessageLength;

  bool get isDemo => provider == 'demo';
  bool get isMealDemo => mealProvider == 'demo';
  bool get isPrescriptionDemo => prescriptionProvider == 'demo';

  factory HealthAssistantStatus.fromJson(Map<String, dynamic> json) =>
      HealthAssistantStatus(
        provider: json['provider'] as String? ?? 'demo',
        mealProvider: json['mealProvider'] as String? ?? 'demo',
        prescriptionProvider:
            json['prescriptionProvider'] as String? ?? 'demo',
        dailyLimit: (json['dailyLimit'] as num?)?.toInt() ?? 40,
        maxMessageLength: (json['maxMessageLength'] as num?)?.toInt() ?? 1500,
      );
}
