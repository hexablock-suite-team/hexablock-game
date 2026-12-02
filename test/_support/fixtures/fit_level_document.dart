import 'dart:convert';

/// Valid 3-cell Hexa Fit catalog entry (a domino and a monomino covering
/// (0,0) (1,0) (0,1)) for level catalog tests.
Map<String, Object?> fitLevelEntry(String levelId, int order) => {
  'levelId': levelId,
  'order': order,
  'shape': [
    [0, 0],
    [1, 0],
    [0, 1],
  ],
  'pieces': [
    [
      [0, 0],
      [1, 0],
    ],
    [
      [0, 0],
    ],
  ],
  'par': {'moves': 3, 'seconds': 30},
  'solution': <Object?>[],
};

/// Level catalog document (`ADR-0010`) holding [fitLevels] in the
/// `hexa_fit` section.
String fitLevelDocument(List<Object?> fitLevels) => jsonEncode({
  'schemaVersion': 1,
  'games': {'hexa_fit': fitLevels},
});

/// Catalog document with [count] valid Hexa Fit levels `fit_1…N`.
String numberedFitLevelDocument(int count) => fitLevelDocument([
  for (var order = 1; order <= count; order++)
    fitLevelEntry('fit_$order', order),
]);
