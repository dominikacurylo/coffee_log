class TasteRating {
  final int? id;
  final int? brewId;
  final int overallScore;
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
  };
  }

  factory TasteRating.fromMap(Map<String, dynamic> map){
    return TasteRating(
      id: map['id'] as int?,
      brewId: map['brewId'] as int?,
      overallScore: map['overallScore'] as int,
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
    );
  }
}