class Bean {
  final int? id;
  final String brand;
  final String? name;
  final String country;
  final String? region;
  final String? altitude;
  final String? process;
  final String roastLevel;
  final String roastDate;
  final int isBlend;
  final String? notes;
  final int isFinished; // 1 when the bag is empty; it moves to the Finished shelf
  final String? finishedAt; // when it was marked finished (null for bags finished before this was saved)
  final int? previousBeanId; // the earlier bag of the same coffee, when this one was "bought again"
  final String? photo; // file name in the app's bag_photos folder (see BagPhotos); null = placeholder

  Bean ({
    this.id,
    required this.brand,
    this.name,
    required this.country,
    this.region,
    this.altitude,
    this.process,
    required this.roastLevel,
    required this.roastDate,
    required this.isBlend,
    this.notes,
    this.isFinished = 0,
    this.finishedAt,
    this.previousBeanId,
    this.photo,
  });

  // How the bag is called everywhere. Speciality bags are mostly known by roaster and origin,
  // so that is the name unless a coffee name was typed in.
  String get title => (name ?? '').trim().isEmpty ? '$brand · $country' : name!;

  // "Espresso roast", or null when the roast wasn't set.
  String? get roastLabel => roastLevel.isEmpty || roastLevel == 'Unknown' ? null : '$roastLevel roast';

  Bean withFinished(bool finished) => _copy(
        isFinished: finished ? 1 : 0,
        finishedAt: finished ? DateTime.now().toIso8601String() : null,
        previousBeanId: previousBeanId,
        photo: photo,
      );

  // Links this bag to an earlier bag of the same coffee, or unlinks it (null).
  Bean withPrevious(int? previous) =>
      _copy(isFinished: isFinished, finishedAt: finishedAt, previousBeanId: previous, photo: photo);

  // Sets or removes (null) the bag's photo.
  Bean withPhoto(String? name) =>
      _copy(isFinished: isFinished, finishedAt: finishedAt, previousBeanId: previousBeanId, photo: name);

  Bean _copy({required int isFinished, required String? finishedAt, required int? previousBeanId, required String? photo}) => Bean(
        id: id,
        brand: brand,
        name: name,
        country: country,
        region: region,
        altitude: altitude,
        process: process,
        roastLevel: roastLevel,
        roastDate: roastDate,
        isBlend: isBlend,
        notes: notes,
        isFinished: isFinished,
        finishedAt: finishedAt,
        previousBeanId: previousBeanId,
        photo: photo,
      );

  // A fresh bag of the same coffee: same details, new roast date, no brews, linked to this bag.
  Bean nextBag(DateTime roastDate) => Bean(
        brand: brand,
        name: name,
        country: country,
        region: region,
        altitude: altitude,
        process: process,
        roastLevel: roastLevel,
        roastDate: roastDate.toIso8601String(),
        isBlend: isBlend,
        notes: notes,
        previousBeanId: id,
        photo: photo, // usually the same bag design; change it on the new bag if not
      );

Map<String, dynamic> toMap(){
    return {
    'id': id,
    'brand' : brand,
    'name' : name,
    'country' : country,
    'region' : region,
    'altitude' : altitude,
    'process' : process,
    'roastLevel' : roastLevel,
    'roastDate' : roastDate,
    'isBlend' : isBlend,
    'notes' : notes,
    'isFinished' : isFinished,
    'finishedAt' : finishedAt,
    'previousBeanId' : previousBeanId,
    'photo' : photo,
    };
}
factory Bean.fromMap(Map<String, dynamic> map) {
  return Bean(
    id: map['id'] as int?,
    brand: map['brand'] as String,
    name: map['name'] as String?,
    country: map['country'] as String,
    region: map['region'] as String?,
    altitude: map['altitude'] as String?,
    process: map['process'] as String?,
    roastLevel: map['roastLevel'] as String,
    roastDate: map['roastDate'] as String,
    isBlend: map['isBlend'] as int,
    notes: map['notes'] as String?,
    isFinished: (map['isFinished'] as int?) ?? 0,
    finishedAt: map['finishedAt'] as String?,
    previousBeanId: map['previousBeanId'] as int?,
    photo: map['photo'] as String?,
  );
}
}