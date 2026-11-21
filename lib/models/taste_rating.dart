class TasteRating {
  final int? id;
  final int? brewId;
  final int overallScore; // 0-100; the user's own judgement, independent of the taste sliders
  final int? acidity;
  final int? sweetness;
  final int? bitterness;
  final int? body;
  final int? aftertaste;
  final int? strength;
  final int? favourite;
  final int? milk;
  final String? flavorTaste;
  final String? notes;
  final String? nextTime; // e.g. "Grind finer · Brew longer"; shown as a tip on the next brew of this bean

  TasteRating ({
    this.id,
    this.brewId,
    required this.overallScore,
    this.acidity,
    this.sweetness,
    this.bitterness,
    this.body,
    this.aftertaste,
    this.strength,
    this.favourite,
    this.milk,
    this.flavorTaste,
    this.notes,
    this.nextTime,
    });

  Map<String, dynamic> toMap() {
    return{
    'id' : id,
    'brewId' : brewId,
    'overallScore' : overallScore,
    'acidity' : acidity,
    'sweetness' : sweetness,
    'bitterness' : bitterness,
    'body' : body,
    'aftertaste' : aftertaste,
    'strength' : strength,
    'favourite' : favourite,
    'milk' : milk,
    'flavorTaste' : flavorTaste,
    'notes' : notes,
    'nextTime' : nextTime,
  };
  }

  factory TasteRating.fromMap(Map<String, dynamic> map){
    return TasteRating(
      id: map['id'] as int?,
      brewId: map['brewId'] as int?,
      overallScore: (map['overallScore'] as int?) ?? 0, // column allows NULL; never seen, but don't crash on it
      acidity: map['acidity'] as int?,
      sweetness: map['sweetness'] as int?,
      bitterness: map['bitterness'] as int?,
      body: map['body'] as int?,
      aftertaste: map['aftertaste'] as int?,
      strength: map['strength'] as int?,
      favourite: map['favourite'] as int?,
      milk: map['milk'] as int?,
      flavorTaste: map['flavorTaste'] as String?,
      notes: map['notes'] as String?,
      nextTime: map['nextTime'] as String?,
    );
  }
}