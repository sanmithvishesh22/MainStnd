// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $VehiclesTable extends Vehicles
    with TableInfo<$VehiclesTable, VehicleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VehiclesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _vehicleIdMeta = const VerificationMeta(
    'vehicleId',
  );
  @override
  late final GeneratedColumn<String> vehicleId = GeneratedColumn<String>(
    'vehicle_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _brandMeta = const VerificationMeta('brand');
  @override
  late final GeneratedColumn<String> brand = GeneratedColumn<String>(
    'brand',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
    'model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _variantMeta = const VerificationMeta(
    'variant',
  );
  @override
  late final GeneratedColumn<String> variant = GeneratedColumn<String>(
    'variant',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _engineDisplacementMeta =
      const VerificationMeta('engineDisplacement');
  @override
  late final GeneratedColumn<double> engineDisplacement =
      GeneratedColumn<double>(
        'engine_displacement',
        aliasedName,
        false,
        type: DriftSqlType.double,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _fuelTypeMeta = const VerificationMeta(
    'fuelType',
  );
  @override
  late final GeneratedColumn<String> fuelType = GeneratedColumn<String>(
    'fuel_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _emissionStandardMeta = const VerificationMeta(
    'emissionStandard',
  );
  @override
  late final GeneratedColumn<String> emissionStandard = GeneratedColumn<String>(
    'emission_standard',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _buildTypeMeta = const VerificationMeta(
    'buildType',
  );
  @override
  late final GeneratedColumn<String> buildType = GeneratedColumn<String>(
    'build_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _buildTypeSourceTextMeta =
      const VerificationMeta('buildTypeSourceText');
  @override
  late final GeneratedColumn<String> buildTypeSourceText =
      GeneratedColumn<String>(
        'build_type_source_text',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _generationMeta = const VerificationMeta(
    'generation',
  );
  @override
  late final GeneratedColumn<String> generation = GeneratedColumn<String>(
    'generation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _productionFromMeta = const VerificationMeta(
    'productionFrom',
  );
  @override
  late final GeneratedColumn<int> productionFrom = GeneratedColumn<int>(
    'production_from',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _productionToMeta = const VerificationMeta(
    'productionTo',
  );
  @override
  late final GeneratedColumn<int> productionTo = GeneratedColumn<int>(
    'production_to',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _marketMeta = const VerificationMeta('market');
  @override
  late final GeneratedColumn<String> market = GeneratedColumn<String>(
    'market',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _manufacturerModelCodeMeta =
      const VerificationMeta('manufacturerModelCode');
  @override
  late final GeneratedColumn<String> manufacturerModelCode =
      GeneratedColumn<String>(
        'manufacturer_model_code',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _verificationStatusMeta =
      const VerificationMeta('verificationStatus');
  @override
  late final GeneratedColumn<String> verificationStatus =
      GeneratedColumn<String>(
        'verification_status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  @override
  late final GeneratedColumnWithTypeConverter<Map<String, dynamic>, String>
  source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<Map<String, dynamic>>($VehiclesTable.$convertersource);
  static const VerificationMeta _lastVerifiedMeta = const VerificationMeta(
    'lastVerified',
  );
  @override
  late final GeneratedColumn<String> lastVerified = GeneratedColumn<String>(
    'last_verified',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    vehicleId,
    brand,
    model,
    variant,
    category,
    engineDisplacement,
    fuelType,
    emissionStandard,
    buildType,
    buildTypeSourceText,
    generation,
    productionFrom,
    productionTo,
    market,
    status,
    manufacturerModelCode,
    verificationStatus,
    source,
    lastVerified,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'vehicles';
  @override
  VerificationContext validateIntegrity(
    Insertable<VehicleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('vehicle_id')) {
      context.handle(
        _vehicleIdMeta,
        vehicleId.isAcceptableOrUnknown(data['vehicle_id']!, _vehicleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_vehicleIdMeta);
    }
    if (data.containsKey('brand')) {
      context.handle(
        _brandMeta,
        brand.isAcceptableOrUnknown(data['brand']!, _brandMeta),
      );
    } else if (isInserting) {
      context.missing(_brandMeta);
    }
    if (data.containsKey('model')) {
      context.handle(
        _modelMeta,
        model.isAcceptableOrUnknown(data['model']!, _modelMeta),
      );
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('variant')) {
      context.handle(
        _variantMeta,
        variant.isAcceptableOrUnknown(data['variant']!, _variantMeta),
      );
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('engine_displacement')) {
      context.handle(
        _engineDisplacementMeta,
        engineDisplacement.isAcceptableOrUnknown(
          data['engine_displacement']!,
          _engineDisplacementMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_engineDisplacementMeta);
    }
    if (data.containsKey('fuel_type')) {
      context.handle(
        _fuelTypeMeta,
        fuelType.isAcceptableOrUnknown(data['fuel_type']!, _fuelTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_fuelTypeMeta);
    }
    if (data.containsKey('emission_standard')) {
      context.handle(
        _emissionStandardMeta,
        emissionStandard.isAcceptableOrUnknown(
          data['emission_standard']!,
          _emissionStandardMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_emissionStandardMeta);
    }
    if (data.containsKey('build_type')) {
      context.handle(
        _buildTypeMeta,
        buildType.isAcceptableOrUnknown(data['build_type']!, _buildTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_buildTypeMeta);
    }
    if (data.containsKey('build_type_source_text')) {
      context.handle(
        _buildTypeSourceTextMeta,
        buildTypeSourceText.isAcceptableOrUnknown(
          data['build_type_source_text']!,
          _buildTypeSourceTextMeta,
        ),
      );
    }
    if (data.containsKey('generation')) {
      context.handle(
        _generationMeta,
        generation.isAcceptableOrUnknown(data['generation']!, _generationMeta),
      );
    } else if (isInserting) {
      context.missing(_generationMeta);
    }
    if (data.containsKey('production_from')) {
      context.handle(
        _productionFromMeta,
        productionFrom.isAcceptableOrUnknown(
          data['production_from']!,
          _productionFromMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_productionFromMeta);
    }
    if (data.containsKey('production_to')) {
      context.handle(
        _productionToMeta,
        productionTo.isAcceptableOrUnknown(
          data['production_to']!,
          _productionToMeta,
        ),
      );
    }
    if (data.containsKey('market')) {
      context.handle(
        _marketMeta,
        market.isAcceptableOrUnknown(data['market']!, _marketMeta),
      );
    } else if (isInserting) {
      context.missing(_marketMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('manufacturer_model_code')) {
      context.handle(
        _manufacturerModelCodeMeta,
        manufacturerModelCode.isAcceptableOrUnknown(
          data['manufacturer_model_code']!,
          _manufacturerModelCodeMeta,
        ),
      );
    }
    if (data.containsKey('verification_status')) {
      context.handle(
        _verificationStatusMeta,
        verificationStatus.isAcceptableOrUnknown(
          data['verification_status']!,
          _verificationStatusMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_verificationStatusMeta);
    }
    if (data.containsKey('last_verified')) {
      context.handle(
        _lastVerifiedMeta,
        lastVerified.isAcceptableOrUnknown(
          data['last_verified']!,
          _lastVerifiedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastVerifiedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {vehicleId};
  @override
  VehicleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VehicleRow(
      vehicleId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}vehicle_id'],
      )!,
      brand: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}brand'],
      )!,
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model'],
      )!,
      variant: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variant'],
      ),
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      engineDisplacement: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}engine_displacement'],
      )!,
      fuelType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fuel_type'],
      )!,
      emissionStandard: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}emission_standard'],
      )!,
      buildType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}build_type'],
      )!,
      buildTypeSourceText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}build_type_source_text'],
      ),
      generation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}generation'],
      )!,
      productionFrom: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}production_from'],
      )!,
      productionTo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}production_to'],
      ),
      market: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}market'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      manufacturerModelCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}manufacturer_model_code'],
      ),
      verificationStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}verification_status'],
      )!,
      source: $VehiclesTable.$convertersource.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}source'],
        )!,
      ),
      lastVerified: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_verified'],
      )!,
    );
  }

  @override
  $VehiclesTable createAlias(String alias) {
    return $VehiclesTable(attachedDatabase, alias);
  }

  static TypeConverter<Map<String, dynamic>, String> $convertersource =
      const JsonMapConverter();
}

class VehicleRow extends DataClass implements Insertable<VehicleRow> {
  /// The Firestore document ID itself. Schema v1.1 Section 9 lists a
  /// duplicate `vehicleId` field inside the document as a removed structure,
  /// and seed.js strips `id` before writing for exactly that reason -- so this
  /// is the primary key, never a column alongside one.
  final String vehicleId;
  final String brand;
  final String model;

  /// Nullable per schema v1.1 Section 2, though both seeded rows carry
  /// "Standard".
  final String? variant;
  final String category;

  /// Exact displacement in cc, so real rather than integer: 398.63, 199.5.
  final double engineDisplacement;
  final String fuelType;
  final String emissionStandard;
  final String buildType;
  final String? buildTypeSourceText;
  final String generation;

  /// Year of first production. Schema v1.1 types this "number/date"; the seed
  /// data uses a plain year, so integer.
  final int productionFrom;

  /// Null for a model still in production.
  final int? productionTo;
  final String market;
  final String status;
  final String? manufacturerModelCode;
  final String verificationStatus;

  /// Provenance, non-nullable now rather than in T-112: that ticket requires
  /// both provenance fields non-nullable in the schema and lands in this same
  /// phase, so adding the columns here avoids a migration inside one week.
  final Map<String, dynamic> source;

  /// ISO date, e.g. 2026-08-16. Text rather than a timestamp because the value
  /// is date-only in Firestore; a timestamp column would invent a time of day
  /// and a timezone the source never stated.
  final String lastVerified;
  const VehicleRow({
    required this.vehicleId,
    required this.brand,
    required this.model,
    this.variant,
    required this.category,
    required this.engineDisplacement,
    required this.fuelType,
    required this.emissionStandard,
    required this.buildType,
    this.buildTypeSourceText,
    required this.generation,
    required this.productionFrom,
    this.productionTo,
    required this.market,
    required this.status,
    this.manufacturerModelCode,
    required this.verificationStatus,
    required this.source,
    required this.lastVerified,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['vehicle_id'] = Variable<String>(vehicleId);
    map['brand'] = Variable<String>(brand);
    map['model'] = Variable<String>(model);
    if (!nullToAbsent || variant != null) {
      map['variant'] = Variable<String>(variant);
    }
    map['category'] = Variable<String>(category);
    map['engine_displacement'] = Variable<double>(engineDisplacement);
    map['fuel_type'] = Variable<String>(fuelType);
    map['emission_standard'] = Variable<String>(emissionStandard);
    map['build_type'] = Variable<String>(buildType);
    if (!nullToAbsent || buildTypeSourceText != null) {
      map['build_type_source_text'] = Variable<String>(buildTypeSourceText);
    }
    map['generation'] = Variable<String>(generation);
    map['production_from'] = Variable<int>(productionFrom);
    if (!nullToAbsent || productionTo != null) {
      map['production_to'] = Variable<int>(productionTo);
    }
    map['market'] = Variable<String>(market);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || manufacturerModelCode != null) {
      map['manufacturer_model_code'] = Variable<String>(manufacturerModelCode);
    }
    map['verification_status'] = Variable<String>(verificationStatus);
    {
      map['source'] = Variable<String>(
        $VehiclesTable.$convertersource.toSql(source),
      );
    }
    map['last_verified'] = Variable<String>(lastVerified);
    return map;
  }

  VehiclesCompanion toCompanion(bool nullToAbsent) {
    return VehiclesCompanion(
      vehicleId: Value(vehicleId),
      brand: Value(brand),
      model: Value(model),
      variant: variant == null && nullToAbsent
          ? const Value.absent()
          : Value(variant),
      category: Value(category),
      engineDisplacement: Value(engineDisplacement),
      fuelType: Value(fuelType),
      emissionStandard: Value(emissionStandard),
      buildType: Value(buildType),
      buildTypeSourceText: buildTypeSourceText == null && nullToAbsent
          ? const Value.absent()
          : Value(buildTypeSourceText),
      generation: Value(generation),
      productionFrom: Value(productionFrom),
      productionTo: productionTo == null && nullToAbsent
          ? const Value.absent()
          : Value(productionTo),
      market: Value(market),
      status: Value(status),
      manufacturerModelCode: manufacturerModelCode == null && nullToAbsent
          ? const Value.absent()
          : Value(manufacturerModelCode),
      verificationStatus: Value(verificationStatus),
      source: Value(source),
      lastVerified: Value(lastVerified),
    );
  }

  factory VehicleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VehicleRow(
      vehicleId: serializer.fromJson<String>(json['vehicleId']),
      brand: serializer.fromJson<String>(json['brand']),
      model: serializer.fromJson<String>(json['model']),
      variant: serializer.fromJson<String?>(json['variant']),
      category: serializer.fromJson<String>(json['category']),
      engineDisplacement: serializer.fromJson<double>(
        json['engineDisplacement'],
      ),
      fuelType: serializer.fromJson<String>(json['fuelType']),
      emissionStandard: serializer.fromJson<String>(json['emissionStandard']),
      buildType: serializer.fromJson<String>(json['buildType']),
      buildTypeSourceText: serializer.fromJson<String?>(
        json['buildTypeSourceText'],
      ),
      generation: serializer.fromJson<String>(json['generation']),
      productionFrom: serializer.fromJson<int>(json['productionFrom']),
      productionTo: serializer.fromJson<int?>(json['productionTo']),
      market: serializer.fromJson<String>(json['market']),
      status: serializer.fromJson<String>(json['status']),
      manufacturerModelCode: serializer.fromJson<String?>(
        json['manufacturerModelCode'],
      ),
      verificationStatus: serializer.fromJson<String>(
        json['verificationStatus'],
      ),
      source: serializer.fromJson<Map<String, dynamic>>(json['source']),
      lastVerified: serializer.fromJson<String>(json['lastVerified']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'vehicleId': serializer.toJson<String>(vehicleId),
      'brand': serializer.toJson<String>(brand),
      'model': serializer.toJson<String>(model),
      'variant': serializer.toJson<String?>(variant),
      'category': serializer.toJson<String>(category),
      'engineDisplacement': serializer.toJson<double>(engineDisplacement),
      'fuelType': serializer.toJson<String>(fuelType),
      'emissionStandard': serializer.toJson<String>(emissionStandard),
      'buildType': serializer.toJson<String>(buildType),
      'buildTypeSourceText': serializer.toJson<String?>(buildTypeSourceText),
      'generation': serializer.toJson<String>(generation),
      'productionFrom': serializer.toJson<int>(productionFrom),
      'productionTo': serializer.toJson<int?>(productionTo),
      'market': serializer.toJson<String>(market),
      'status': serializer.toJson<String>(status),
      'manufacturerModelCode': serializer.toJson<String?>(
        manufacturerModelCode,
      ),
      'verificationStatus': serializer.toJson<String>(verificationStatus),
      'source': serializer.toJson<Map<String, dynamic>>(source),
      'lastVerified': serializer.toJson<String>(lastVerified),
    };
  }

  VehicleRow copyWith({
    String? vehicleId,
    String? brand,
    String? model,
    Value<String?> variant = const Value.absent(),
    String? category,
    double? engineDisplacement,
    String? fuelType,
    String? emissionStandard,
    String? buildType,
    Value<String?> buildTypeSourceText = const Value.absent(),
    String? generation,
    int? productionFrom,
    Value<int?> productionTo = const Value.absent(),
    String? market,
    String? status,
    Value<String?> manufacturerModelCode = const Value.absent(),
    String? verificationStatus,
    Map<String, dynamic>? source,
    String? lastVerified,
  }) => VehicleRow(
    vehicleId: vehicleId ?? this.vehicleId,
    brand: brand ?? this.brand,
    model: model ?? this.model,
    variant: variant.present ? variant.value : this.variant,
    category: category ?? this.category,
    engineDisplacement: engineDisplacement ?? this.engineDisplacement,
    fuelType: fuelType ?? this.fuelType,
    emissionStandard: emissionStandard ?? this.emissionStandard,
    buildType: buildType ?? this.buildType,
    buildTypeSourceText: buildTypeSourceText.present
        ? buildTypeSourceText.value
        : this.buildTypeSourceText,
    generation: generation ?? this.generation,
    productionFrom: productionFrom ?? this.productionFrom,
    productionTo: productionTo.present ? productionTo.value : this.productionTo,
    market: market ?? this.market,
    status: status ?? this.status,
    manufacturerModelCode: manufacturerModelCode.present
        ? manufacturerModelCode.value
        : this.manufacturerModelCode,
    verificationStatus: verificationStatus ?? this.verificationStatus,
    source: source ?? this.source,
    lastVerified: lastVerified ?? this.lastVerified,
  );
  VehicleRow copyWithCompanion(VehiclesCompanion data) {
    return VehicleRow(
      vehicleId: data.vehicleId.present ? data.vehicleId.value : this.vehicleId,
      brand: data.brand.present ? data.brand.value : this.brand,
      model: data.model.present ? data.model.value : this.model,
      variant: data.variant.present ? data.variant.value : this.variant,
      category: data.category.present ? data.category.value : this.category,
      engineDisplacement: data.engineDisplacement.present
          ? data.engineDisplacement.value
          : this.engineDisplacement,
      fuelType: data.fuelType.present ? data.fuelType.value : this.fuelType,
      emissionStandard: data.emissionStandard.present
          ? data.emissionStandard.value
          : this.emissionStandard,
      buildType: data.buildType.present ? data.buildType.value : this.buildType,
      buildTypeSourceText: data.buildTypeSourceText.present
          ? data.buildTypeSourceText.value
          : this.buildTypeSourceText,
      generation: data.generation.present
          ? data.generation.value
          : this.generation,
      productionFrom: data.productionFrom.present
          ? data.productionFrom.value
          : this.productionFrom,
      productionTo: data.productionTo.present
          ? data.productionTo.value
          : this.productionTo,
      market: data.market.present ? data.market.value : this.market,
      status: data.status.present ? data.status.value : this.status,
      manufacturerModelCode: data.manufacturerModelCode.present
          ? data.manufacturerModelCode.value
          : this.manufacturerModelCode,
      verificationStatus: data.verificationStatus.present
          ? data.verificationStatus.value
          : this.verificationStatus,
      source: data.source.present ? data.source.value : this.source,
      lastVerified: data.lastVerified.present
          ? data.lastVerified.value
          : this.lastVerified,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VehicleRow(')
          ..write('vehicleId: $vehicleId, ')
          ..write('brand: $brand, ')
          ..write('model: $model, ')
          ..write('variant: $variant, ')
          ..write('category: $category, ')
          ..write('engineDisplacement: $engineDisplacement, ')
          ..write('fuelType: $fuelType, ')
          ..write('emissionStandard: $emissionStandard, ')
          ..write('buildType: $buildType, ')
          ..write('buildTypeSourceText: $buildTypeSourceText, ')
          ..write('generation: $generation, ')
          ..write('productionFrom: $productionFrom, ')
          ..write('productionTo: $productionTo, ')
          ..write('market: $market, ')
          ..write('status: $status, ')
          ..write('manufacturerModelCode: $manufacturerModelCode, ')
          ..write('verificationStatus: $verificationStatus, ')
          ..write('source: $source, ')
          ..write('lastVerified: $lastVerified')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    vehicleId,
    brand,
    model,
    variant,
    category,
    engineDisplacement,
    fuelType,
    emissionStandard,
    buildType,
    buildTypeSourceText,
    generation,
    productionFrom,
    productionTo,
    market,
    status,
    manufacturerModelCode,
    verificationStatus,
    source,
    lastVerified,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VehicleRow &&
          other.vehicleId == this.vehicleId &&
          other.brand == this.brand &&
          other.model == this.model &&
          other.variant == this.variant &&
          other.category == this.category &&
          other.engineDisplacement == this.engineDisplacement &&
          other.fuelType == this.fuelType &&
          other.emissionStandard == this.emissionStandard &&
          other.buildType == this.buildType &&
          other.buildTypeSourceText == this.buildTypeSourceText &&
          other.generation == this.generation &&
          other.productionFrom == this.productionFrom &&
          other.productionTo == this.productionTo &&
          other.market == this.market &&
          other.status == this.status &&
          other.manufacturerModelCode == this.manufacturerModelCode &&
          other.verificationStatus == this.verificationStatus &&
          other.source == this.source &&
          other.lastVerified == this.lastVerified);
}

class VehiclesCompanion extends UpdateCompanion<VehicleRow> {
  final Value<String> vehicleId;
  final Value<String> brand;
  final Value<String> model;
  final Value<String?> variant;
  final Value<String> category;
  final Value<double> engineDisplacement;
  final Value<String> fuelType;
  final Value<String> emissionStandard;
  final Value<String> buildType;
  final Value<String?> buildTypeSourceText;
  final Value<String> generation;
  final Value<int> productionFrom;
  final Value<int?> productionTo;
  final Value<String> market;
  final Value<String> status;
  final Value<String?> manufacturerModelCode;
  final Value<String> verificationStatus;
  final Value<Map<String, dynamic>> source;
  final Value<String> lastVerified;
  final Value<int> rowid;
  const VehiclesCompanion({
    this.vehicleId = const Value.absent(),
    this.brand = const Value.absent(),
    this.model = const Value.absent(),
    this.variant = const Value.absent(),
    this.category = const Value.absent(),
    this.engineDisplacement = const Value.absent(),
    this.fuelType = const Value.absent(),
    this.emissionStandard = const Value.absent(),
    this.buildType = const Value.absent(),
    this.buildTypeSourceText = const Value.absent(),
    this.generation = const Value.absent(),
    this.productionFrom = const Value.absent(),
    this.productionTo = const Value.absent(),
    this.market = const Value.absent(),
    this.status = const Value.absent(),
    this.manufacturerModelCode = const Value.absent(),
    this.verificationStatus = const Value.absent(),
    this.source = const Value.absent(),
    this.lastVerified = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VehiclesCompanion.insert({
    required String vehicleId,
    required String brand,
    required String model,
    this.variant = const Value.absent(),
    required String category,
    required double engineDisplacement,
    required String fuelType,
    required String emissionStandard,
    required String buildType,
    this.buildTypeSourceText = const Value.absent(),
    required String generation,
    required int productionFrom,
    this.productionTo = const Value.absent(),
    required String market,
    required String status,
    this.manufacturerModelCode = const Value.absent(),
    required String verificationStatus,
    required Map<String, dynamic> source,
    required String lastVerified,
    this.rowid = const Value.absent(),
  }) : vehicleId = Value(vehicleId),
       brand = Value(brand),
       model = Value(model),
       category = Value(category),
       engineDisplacement = Value(engineDisplacement),
       fuelType = Value(fuelType),
       emissionStandard = Value(emissionStandard),
       buildType = Value(buildType),
       generation = Value(generation),
       productionFrom = Value(productionFrom),
       market = Value(market),
       status = Value(status),
       verificationStatus = Value(verificationStatus),
       source = Value(source),
       lastVerified = Value(lastVerified);
  static Insertable<VehicleRow> custom({
    Expression<String>? vehicleId,
    Expression<String>? brand,
    Expression<String>? model,
    Expression<String>? variant,
    Expression<String>? category,
    Expression<double>? engineDisplacement,
    Expression<String>? fuelType,
    Expression<String>? emissionStandard,
    Expression<String>? buildType,
    Expression<String>? buildTypeSourceText,
    Expression<String>? generation,
    Expression<int>? productionFrom,
    Expression<int>? productionTo,
    Expression<String>? market,
    Expression<String>? status,
    Expression<String>? manufacturerModelCode,
    Expression<String>? verificationStatus,
    Expression<String>? source,
    Expression<String>? lastVerified,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (brand != null) 'brand': brand,
      if (model != null) 'model': model,
      if (variant != null) 'variant': variant,
      if (category != null) 'category': category,
      if (engineDisplacement != null) 'engine_displacement': engineDisplacement,
      if (fuelType != null) 'fuel_type': fuelType,
      if (emissionStandard != null) 'emission_standard': emissionStandard,
      if (buildType != null) 'build_type': buildType,
      if (buildTypeSourceText != null)
        'build_type_source_text': buildTypeSourceText,
      if (generation != null) 'generation': generation,
      if (productionFrom != null) 'production_from': productionFrom,
      if (productionTo != null) 'production_to': productionTo,
      if (market != null) 'market': market,
      if (status != null) 'status': status,
      if (manufacturerModelCode != null)
        'manufacturer_model_code': manufacturerModelCode,
      if (verificationStatus != null) 'verification_status': verificationStatus,
      if (source != null) 'source': source,
      if (lastVerified != null) 'last_verified': lastVerified,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VehiclesCompanion copyWith({
    Value<String>? vehicleId,
    Value<String>? brand,
    Value<String>? model,
    Value<String?>? variant,
    Value<String>? category,
    Value<double>? engineDisplacement,
    Value<String>? fuelType,
    Value<String>? emissionStandard,
    Value<String>? buildType,
    Value<String?>? buildTypeSourceText,
    Value<String>? generation,
    Value<int>? productionFrom,
    Value<int?>? productionTo,
    Value<String>? market,
    Value<String>? status,
    Value<String?>? manufacturerModelCode,
    Value<String>? verificationStatus,
    Value<Map<String, dynamic>>? source,
    Value<String>? lastVerified,
    Value<int>? rowid,
  }) {
    return VehiclesCompanion(
      vehicleId: vehicleId ?? this.vehicleId,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      variant: variant ?? this.variant,
      category: category ?? this.category,
      engineDisplacement: engineDisplacement ?? this.engineDisplacement,
      fuelType: fuelType ?? this.fuelType,
      emissionStandard: emissionStandard ?? this.emissionStandard,
      buildType: buildType ?? this.buildType,
      buildTypeSourceText: buildTypeSourceText ?? this.buildTypeSourceText,
      generation: generation ?? this.generation,
      productionFrom: productionFrom ?? this.productionFrom,
      productionTo: productionTo ?? this.productionTo,
      market: market ?? this.market,
      status: status ?? this.status,
      manufacturerModelCode:
          manufacturerModelCode ?? this.manufacturerModelCode,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      source: source ?? this.source,
      lastVerified: lastVerified ?? this.lastVerified,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (vehicleId.present) {
      map['vehicle_id'] = Variable<String>(vehicleId.value);
    }
    if (brand.present) {
      map['brand'] = Variable<String>(brand.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (variant.present) {
      map['variant'] = Variable<String>(variant.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (engineDisplacement.present) {
      map['engine_displacement'] = Variable<double>(engineDisplacement.value);
    }
    if (fuelType.present) {
      map['fuel_type'] = Variable<String>(fuelType.value);
    }
    if (emissionStandard.present) {
      map['emission_standard'] = Variable<String>(emissionStandard.value);
    }
    if (buildType.present) {
      map['build_type'] = Variable<String>(buildType.value);
    }
    if (buildTypeSourceText.present) {
      map['build_type_source_text'] = Variable<String>(
        buildTypeSourceText.value,
      );
    }
    if (generation.present) {
      map['generation'] = Variable<String>(generation.value);
    }
    if (productionFrom.present) {
      map['production_from'] = Variable<int>(productionFrom.value);
    }
    if (productionTo.present) {
      map['production_to'] = Variable<int>(productionTo.value);
    }
    if (market.present) {
      map['market'] = Variable<String>(market.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (manufacturerModelCode.present) {
      map['manufacturer_model_code'] = Variable<String>(
        manufacturerModelCode.value,
      );
    }
    if (verificationStatus.present) {
      map['verification_status'] = Variable<String>(verificationStatus.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(
        $VehiclesTable.$convertersource.toSql(source.value),
      );
    }
    if (lastVerified.present) {
      map['last_verified'] = Variable<String>(lastVerified.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VehiclesCompanion(')
          ..write('vehicleId: $vehicleId, ')
          ..write('brand: $brand, ')
          ..write('model: $model, ')
          ..write('variant: $variant, ')
          ..write('category: $category, ')
          ..write('engineDisplacement: $engineDisplacement, ')
          ..write('fuelType: $fuelType, ')
          ..write('emissionStandard: $emissionStandard, ')
          ..write('buildType: $buildType, ')
          ..write('buildTypeSourceText: $buildTypeSourceText, ')
          ..write('generation: $generation, ')
          ..write('productionFrom: $productionFrom, ')
          ..write('productionTo: $productionTo, ')
          ..write('market: $market, ')
          ..write('status: $status, ')
          ..write('manufacturerModelCode: $manufacturerModelCode, ')
          ..write('verificationStatus: $verificationStatus, ')
          ..write('source: $source, ')
          ..write('lastVerified: $lastVerified, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ServiceIntervalRulesTable extends ServiceIntervalRules
    with TableInfo<$ServiceIntervalRulesTable, ServiceIntervalRuleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ServiceIntervalRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _vehicleIdMeta = const VerificationMeta(
    'vehicleId',
  );
  @override
  late final GeneratedColumn<String> vehicleId = GeneratedColumn<String>(
    'vehicle_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _costTierMeta = const VerificationMeta(
    'costTier',
  );
  @override
  late final GeneratedColumn<String> costTier = GeneratedColumn<String>(
    'cost_tier',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<dynamic>, String>
  serviceSchedule =
      GeneratedColumn<String>(
        'service_schedule',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<List<dynamic>>(
        $ServiceIntervalRulesTable.$converterserviceSchedule,
      );
  @override
  late final GeneratedColumnWithTypeConverter<Map<String, dynamic>, String>
  source =
      GeneratedColumn<String>(
        'source',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Map<String, dynamic>>(
        $ServiceIntervalRulesTable.$convertersource,
      );
  static const VerificationMeta _lastVerifiedMeta = const VerificationMeta(
    'lastVerified',
  );
  @override
  late final GeneratedColumn<String> lastVerified = GeneratedColumn<String>(
    'last_verified',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    vehicleId,
    costTier,
    serviceSchedule,
    source,
    lastVerified,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'service_interval_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<ServiceIntervalRuleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('vehicle_id')) {
      context.handle(
        _vehicleIdMeta,
        vehicleId.isAcceptableOrUnknown(data['vehicle_id']!, _vehicleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_vehicleIdMeta);
    }
    if (data.containsKey('cost_tier')) {
      context.handle(
        _costTierMeta,
        costTier.isAcceptableOrUnknown(data['cost_tier']!, _costTierMeta),
      );
    } else if (isInserting) {
      context.missing(_costTierMeta);
    }
    if (data.containsKey('last_verified')) {
      context.handle(
        _lastVerifiedMeta,
        lastVerified.isAcceptableOrUnknown(
          data['last_verified']!,
          _lastVerifiedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastVerifiedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {vehicleId};
  @override
  ServiceIntervalRuleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ServiceIntervalRuleRow(
      vehicleId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}vehicle_id'],
      )!,
      costTier: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cost_tier'],
      )!,
      serviceSchedule: $ServiceIntervalRulesTable.$converterserviceSchedule
          .fromSql(
            attachedDatabase.typeMapping.read(
              DriftSqlType.string,
              data['${effectivePrefix}service_schedule'],
            )!,
          ),
      source: $ServiceIntervalRulesTable.$convertersource.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}source'],
        )!,
      ),
      lastVerified: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_verified'],
      )!,
    );
  }

  @override
  $ServiceIntervalRulesTable createAlias(String alias) {
    return $ServiceIntervalRulesTable(attachedDatabase, alias);
  }

  static TypeConverter<List<dynamic>, String> $converterserviceSchedule =
      const JsonListConverter();
  static TypeConverter<Map<String, dynamic>, String> $convertersource =
      const JsonMapConverter();
}

class ServiceIntervalRuleRow extends DataClass
    implements Insertable<ServiceIntervalRuleRow> {
  /// The document ID is the exact vehicleId, not a duplicated field.
  final String vehicleId;

  /// economy | mid-range | premium. Required, deliberately unlike the four
  /// nullable fields nearby, and NOT relaxed to nullable to make stale data
  /// parse -- fix the data instead.
  ///
  /// No CHECK constraint on the allowed set, on purpose: T-103 exercises its
  /// typed failure against a fixture holding a bad tier such as `medium`, and
  /// a database-level CHECK would reject that row before the parse layer ever
  /// saw it, making the failure path untestable through this database.
  final String costTier;
  final List<dynamic> serviceSchedule;
  final Map<String, dynamic> source;
  final String lastVerified;
  const ServiceIntervalRuleRow({
    required this.vehicleId,
    required this.costTier,
    required this.serviceSchedule,
    required this.source,
    required this.lastVerified,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['vehicle_id'] = Variable<String>(vehicleId);
    map['cost_tier'] = Variable<String>(costTier);
    {
      map['service_schedule'] = Variable<String>(
        $ServiceIntervalRulesTable.$converterserviceSchedule.toSql(
          serviceSchedule,
        ),
      );
    }
    {
      map['source'] = Variable<String>(
        $ServiceIntervalRulesTable.$convertersource.toSql(source),
      );
    }
    map['last_verified'] = Variable<String>(lastVerified);
    return map;
  }

  ServiceIntervalRulesCompanion toCompanion(bool nullToAbsent) {
    return ServiceIntervalRulesCompanion(
      vehicleId: Value(vehicleId),
      costTier: Value(costTier),
      serviceSchedule: Value(serviceSchedule),
      source: Value(source),
      lastVerified: Value(lastVerified),
    );
  }

  factory ServiceIntervalRuleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ServiceIntervalRuleRow(
      vehicleId: serializer.fromJson<String>(json['vehicleId']),
      costTier: serializer.fromJson<String>(json['costTier']),
      serviceSchedule: serializer.fromJson<List<dynamic>>(
        json['serviceSchedule'],
      ),
      source: serializer.fromJson<Map<String, dynamic>>(json['source']),
      lastVerified: serializer.fromJson<String>(json['lastVerified']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'vehicleId': serializer.toJson<String>(vehicleId),
      'costTier': serializer.toJson<String>(costTier),
      'serviceSchedule': serializer.toJson<List<dynamic>>(serviceSchedule),
      'source': serializer.toJson<Map<String, dynamic>>(source),
      'lastVerified': serializer.toJson<String>(lastVerified),
    };
  }

  ServiceIntervalRuleRow copyWith({
    String? vehicleId,
    String? costTier,
    List<dynamic>? serviceSchedule,
    Map<String, dynamic>? source,
    String? lastVerified,
  }) => ServiceIntervalRuleRow(
    vehicleId: vehicleId ?? this.vehicleId,
    costTier: costTier ?? this.costTier,
    serviceSchedule: serviceSchedule ?? this.serviceSchedule,
    source: source ?? this.source,
    lastVerified: lastVerified ?? this.lastVerified,
  );
  ServiceIntervalRuleRow copyWithCompanion(ServiceIntervalRulesCompanion data) {
    return ServiceIntervalRuleRow(
      vehicleId: data.vehicleId.present ? data.vehicleId.value : this.vehicleId,
      costTier: data.costTier.present ? data.costTier.value : this.costTier,
      serviceSchedule: data.serviceSchedule.present
          ? data.serviceSchedule.value
          : this.serviceSchedule,
      source: data.source.present ? data.source.value : this.source,
      lastVerified: data.lastVerified.present
          ? data.lastVerified.value
          : this.lastVerified,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ServiceIntervalRuleRow(')
          ..write('vehicleId: $vehicleId, ')
          ..write('costTier: $costTier, ')
          ..write('serviceSchedule: $serviceSchedule, ')
          ..write('source: $source, ')
          ..write('lastVerified: $lastVerified')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(vehicleId, costTier, serviceSchedule, source, lastVerified);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ServiceIntervalRuleRow &&
          other.vehicleId == this.vehicleId &&
          other.costTier == this.costTier &&
          other.serviceSchedule == this.serviceSchedule &&
          other.source == this.source &&
          other.lastVerified == this.lastVerified);
}

class ServiceIntervalRulesCompanion
    extends UpdateCompanion<ServiceIntervalRuleRow> {
  final Value<String> vehicleId;
  final Value<String> costTier;
  final Value<List<dynamic>> serviceSchedule;
  final Value<Map<String, dynamic>> source;
  final Value<String> lastVerified;
  final Value<int> rowid;
  const ServiceIntervalRulesCompanion({
    this.vehicleId = const Value.absent(),
    this.costTier = const Value.absent(),
    this.serviceSchedule = const Value.absent(),
    this.source = const Value.absent(),
    this.lastVerified = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ServiceIntervalRulesCompanion.insert({
    required String vehicleId,
    required String costTier,
    required List<dynamic> serviceSchedule,
    required Map<String, dynamic> source,
    required String lastVerified,
    this.rowid = const Value.absent(),
  }) : vehicleId = Value(vehicleId),
       costTier = Value(costTier),
       serviceSchedule = Value(serviceSchedule),
       source = Value(source),
       lastVerified = Value(lastVerified);
  static Insertable<ServiceIntervalRuleRow> custom({
    Expression<String>? vehicleId,
    Expression<String>? costTier,
    Expression<String>? serviceSchedule,
    Expression<String>? source,
    Expression<String>? lastVerified,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (costTier != null) 'cost_tier': costTier,
      if (serviceSchedule != null) 'service_schedule': serviceSchedule,
      if (source != null) 'source': source,
      if (lastVerified != null) 'last_verified': lastVerified,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ServiceIntervalRulesCompanion copyWith({
    Value<String>? vehicleId,
    Value<String>? costTier,
    Value<List<dynamic>>? serviceSchedule,
    Value<Map<String, dynamic>>? source,
    Value<String>? lastVerified,
    Value<int>? rowid,
  }) {
    return ServiceIntervalRulesCompanion(
      vehicleId: vehicleId ?? this.vehicleId,
      costTier: costTier ?? this.costTier,
      serviceSchedule: serviceSchedule ?? this.serviceSchedule,
      source: source ?? this.source,
      lastVerified: lastVerified ?? this.lastVerified,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (vehicleId.present) {
      map['vehicle_id'] = Variable<String>(vehicleId.value);
    }
    if (costTier.present) {
      map['cost_tier'] = Variable<String>(costTier.value);
    }
    if (serviceSchedule.present) {
      map['service_schedule'] = Variable<String>(
        $ServiceIntervalRulesTable.$converterserviceSchedule.toSql(
          serviceSchedule.value,
        ),
      );
    }
    if (source.present) {
      map['source'] = Variable<String>(
        $ServiceIntervalRulesTable.$convertersource.toSql(source.value),
      );
    }
    if (lastVerified.present) {
      map['last_verified'] = Variable<String>(lastVerified.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ServiceIntervalRulesCompanion(')
          ..write('vehicleId: $vehicleId, ')
          ..write('costTier: $costTier, ')
          ..write('serviceSchedule: $serviceSchedule, ')
          ..write('source: $source, ')
          ..write('lastVerified: $lastVerified, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WarrantyRulesTable extends WarrantyRules
    with TableInfo<$WarrantyRulesTable, WarrantyRuleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WarrantyRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _brandIdMeta = const VerificationMeta(
    'brandId',
  );
  @override
  late final GeneratedColumn<String> brandId = GeneratedColumn<String>(
    'brand_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _brandMeta = const VerificationMeta('brand');
  @override
  late final GeneratedColumn<String> brand = GeneratedColumn<String>(
    'brand',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _warrantyPeriodMonthsMeta =
      const VerificationMeta('warrantyPeriodMonths');
  @override
  late final GeneratedColumn<int> warrantyPeriodMonths = GeneratedColumn<int>(
    'warranty_period_months',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _warrantyPeriodKmMeta = const VerificationMeta(
    'warrantyPeriodKm',
  );
  @override
  late final GeneratedColumn<int> warrantyPeriodKm = GeneratedColumn<int>(
    'warranty_period_km',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _paidServiceWindowDaysMeta =
      const VerificationMeta('paidServiceWindowDays');
  @override
  late final GeneratedColumn<int> paidServiceWindowDays = GeneratedColumn<int>(
    'paid_service_window_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _disclaimerNoteMeta = const VerificationMeta(
    'disclaimerNote',
  );
  @override
  late final GeneratedColumn<String> disclaimerNote = GeneratedColumn<String>(
    'disclaimer_note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<dynamic>, String>
  conditions = GeneratedColumn<String>(
    'conditions',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<List<dynamic>>($WarrantyRulesTable.$converterconditions);
  @override
  late final GeneratedColumnWithTypeConverter<Map<String, dynamic>, String>
  source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<Map<String, dynamic>>($WarrantyRulesTable.$convertersource);
  static const VerificationMeta _lastVerifiedMeta = const VerificationMeta(
    'lastVerified',
  );
  @override
  late final GeneratedColumn<String> lastVerified = GeneratedColumn<String>(
    'last_verified',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    brandId,
    brand,
    warrantyPeriodMonths,
    warrantyPeriodKm,
    paidServiceWindowDays,
    disclaimerNote,
    conditions,
    source,
    lastVerified,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'warranty_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<WarrantyRuleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('brand_id')) {
      context.handle(
        _brandIdMeta,
        brandId.isAcceptableOrUnknown(data['brand_id']!, _brandIdMeta),
      );
    } else if (isInserting) {
      context.missing(_brandIdMeta);
    }
    if (data.containsKey('brand')) {
      context.handle(
        _brandMeta,
        brand.isAcceptableOrUnknown(data['brand']!, _brandMeta),
      );
    } else if (isInserting) {
      context.missing(_brandMeta);
    }
    if (data.containsKey('warranty_period_months')) {
      context.handle(
        _warrantyPeriodMonthsMeta,
        warrantyPeriodMonths.isAcceptableOrUnknown(
          data['warranty_period_months']!,
          _warrantyPeriodMonthsMeta,
        ),
      );
    }
    if (data.containsKey('warranty_period_km')) {
      context.handle(
        _warrantyPeriodKmMeta,
        warrantyPeriodKm.isAcceptableOrUnknown(
          data['warranty_period_km']!,
          _warrantyPeriodKmMeta,
        ),
      );
    }
    if (data.containsKey('paid_service_window_days')) {
      context.handle(
        _paidServiceWindowDaysMeta,
        paidServiceWindowDays.isAcceptableOrUnknown(
          data['paid_service_window_days']!,
          _paidServiceWindowDaysMeta,
        ),
      );
    }
    if (data.containsKey('disclaimer_note')) {
      context.handle(
        _disclaimerNoteMeta,
        disclaimerNote.isAcceptableOrUnknown(
          data['disclaimer_note']!,
          _disclaimerNoteMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_disclaimerNoteMeta);
    }
    if (data.containsKey('last_verified')) {
      context.handle(
        _lastVerifiedMeta,
        lastVerified.isAcceptableOrUnknown(
          data['last_verified']!,
          _lastVerifiedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastVerifiedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {brandId};
  @override
  WarrantyRuleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WarrantyRuleRow(
      brandId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}brand_id'],
      )!,
      brand: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}brand'],
      )!,
      warrantyPeriodMonths: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}warranty_period_months'],
      ),
      warrantyPeriodKm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}warranty_period_km'],
      ),
      paidServiceWindowDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paid_service_window_days'],
      ),
      disclaimerNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}disclaimer_note'],
      )!,
      conditions: $WarrantyRulesTable.$converterconditions.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}conditions'],
        )!,
      ),
      source: $WarrantyRulesTable.$convertersource.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}source'],
        )!,
      ),
      lastVerified: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_verified'],
      )!,
    );
  }

  @override
  $WarrantyRulesTable createAlias(String alias) {
    return $WarrantyRulesTable(attachedDatabase, alias);
  }

  static TypeConverter<List<dynamic>, String> $converterconditions =
      const JsonListConverter();
  static TypeConverter<Map<String, dynamic>, String> $convertersource =
      const JsonMapConverter();
}

class WarrantyRuleRow extends DataClass implements Insertable<WarrantyRuleRow> {
  /// The document ID: a brand slug such as `ktm`. Distinct from [brand], the
  /// display form `KTM` -- which is why seed.js keeps `brand` as a real field
  /// here while stripping it from the other two collections. Not duplication.
  final String brandId;
  final String brand;

  /// All three of these are nullable per schema v1.1 Section 5, though the two
  /// seeded brands populate months and the paid-service window.
  final int? warrantyPeriodMonths;
  final int? warrantyPeriodKm;
  final int? paidServiceWindowDays;
  final String disclaimerNote;
  final List<dynamic> conditions;
  final Map<String, dynamic> source;
  final String lastVerified;
  const WarrantyRuleRow({
    required this.brandId,
    required this.brand,
    this.warrantyPeriodMonths,
    this.warrantyPeriodKm,
    this.paidServiceWindowDays,
    required this.disclaimerNote,
    required this.conditions,
    required this.source,
    required this.lastVerified,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['brand_id'] = Variable<String>(brandId);
    map['brand'] = Variable<String>(brand);
    if (!nullToAbsent || warrantyPeriodMonths != null) {
      map['warranty_period_months'] = Variable<int>(warrantyPeriodMonths);
    }
    if (!nullToAbsent || warrantyPeriodKm != null) {
      map['warranty_period_km'] = Variable<int>(warrantyPeriodKm);
    }
    if (!nullToAbsent || paidServiceWindowDays != null) {
      map['paid_service_window_days'] = Variable<int>(paidServiceWindowDays);
    }
    map['disclaimer_note'] = Variable<String>(disclaimerNote);
    {
      map['conditions'] = Variable<String>(
        $WarrantyRulesTable.$converterconditions.toSql(conditions),
      );
    }
    {
      map['source'] = Variable<String>(
        $WarrantyRulesTable.$convertersource.toSql(source),
      );
    }
    map['last_verified'] = Variable<String>(lastVerified);
    return map;
  }

  WarrantyRulesCompanion toCompanion(bool nullToAbsent) {
    return WarrantyRulesCompanion(
      brandId: Value(brandId),
      brand: Value(brand),
      warrantyPeriodMonths: warrantyPeriodMonths == null && nullToAbsent
          ? const Value.absent()
          : Value(warrantyPeriodMonths),
      warrantyPeriodKm: warrantyPeriodKm == null && nullToAbsent
          ? const Value.absent()
          : Value(warrantyPeriodKm),
      paidServiceWindowDays: paidServiceWindowDays == null && nullToAbsent
          ? const Value.absent()
          : Value(paidServiceWindowDays),
      disclaimerNote: Value(disclaimerNote),
      conditions: Value(conditions),
      source: Value(source),
      lastVerified: Value(lastVerified),
    );
  }

  factory WarrantyRuleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WarrantyRuleRow(
      brandId: serializer.fromJson<String>(json['brandId']),
      brand: serializer.fromJson<String>(json['brand']),
      warrantyPeriodMonths: serializer.fromJson<int?>(
        json['warrantyPeriodMonths'],
      ),
      warrantyPeriodKm: serializer.fromJson<int?>(json['warrantyPeriodKm']),
      paidServiceWindowDays: serializer.fromJson<int?>(
        json['paidServiceWindowDays'],
      ),
      disclaimerNote: serializer.fromJson<String>(json['disclaimerNote']),
      conditions: serializer.fromJson<List<dynamic>>(json['conditions']),
      source: serializer.fromJson<Map<String, dynamic>>(json['source']),
      lastVerified: serializer.fromJson<String>(json['lastVerified']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'brandId': serializer.toJson<String>(brandId),
      'brand': serializer.toJson<String>(brand),
      'warrantyPeriodMonths': serializer.toJson<int?>(warrantyPeriodMonths),
      'warrantyPeriodKm': serializer.toJson<int?>(warrantyPeriodKm),
      'paidServiceWindowDays': serializer.toJson<int?>(paidServiceWindowDays),
      'disclaimerNote': serializer.toJson<String>(disclaimerNote),
      'conditions': serializer.toJson<List<dynamic>>(conditions),
      'source': serializer.toJson<Map<String, dynamic>>(source),
      'lastVerified': serializer.toJson<String>(lastVerified),
    };
  }

  WarrantyRuleRow copyWith({
    String? brandId,
    String? brand,
    Value<int?> warrantyPeriodMonths = const Value.absent(),
    Value<int?> warrantyPeriodKm = const Value.absent(),
    Value<int?> paidServiceWindowDays = const Value.absent(),
    String? disclaimerNote,
    List<dynamic>? conditions,
    Map<String, dynamic>? source,
    String? lastVerified,
  }) => WarrantyRuleRow(
    brandId: brandId ?? this.brandId,
    brand: brand ?? this.brand,
    warrantyPeriodMonths: warrantyPeriodMonths.present
        ? warrantyPeriodMonths.value
        : this.warrantyPeriodMonths,
    warrantyPeriodKm: warrantyPeriodKm.present
        ? warrantyPeriodKm.value
        : this.warrantyPeriodKm,
    paidServiceWindowDays: paidServiceWindowDays.present
        ? paidServiceWindowDays.value
        : this.paidServiceWindowDays,
    disclaimerNote: disclaimerNote ?? this.disclaimerNote,
    conditions: conditions ?? this.conditions,
    source: source ?? this.source,
    lastVerified: lastVerified ?? this.lastVerified,
  );
  WarrantyRuleRow copyWithCompanion(WarrantyRulesCompanion data) {
    return WarrantyRuleRow(
      brandId: data.brandId.present ? data.brandId.value : this.brandId,
      brand: data.brand.present ? data.brand.value : this.brand,
      warrantyPeriodMonths: data.warrantyPeriodMonths.present
          ? data.warrantyPeriodMonths.value
          : this.warrantyPeriodMonths,
      warrantyPeriodKm: data.warrantyPeriodKm.present
          ? data.warrantyPeriodKm.value
          : this.warrantyPeriodKm,
      paidServiceWindowDays: data.paidServiceWindowDays.present
          ? data.paidServiceWindowDays.value
          : this.paidServiceWindowDays,
      disclaimerNote: data.disclaimerNote.present
          ? data.disclaimerNote.value
          : this.disclaimerNote,
      conditions: data.conditions.present
          ? data.conditions.value
          : this.conditions,
      source: data.source.present ? data.source.value : this.source,
      lastVerified: data.lastVerified.present
          ? data.lastVerified.value
          : this.lastVerified,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WarrantyRuleRow(')
          ..write('brandId: $brandId, ')
          ..write('brand: $brand, ')
          ..write('warrantyPeriodMonths: $warrantyPeriodMonths, ')
          ..write('warrantyPeriodKm: $warrantyPeriodKm, ')
          ..write('paidServiceWindowDays: $paidServiceWindowDays, ')
          ..write('disclaimerNote: $disclaimerNote, ')
          ..write('conditions: $conditions, ')
          ..write('source: $source, ')
          ..write('lastVerified: $lastVerified')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    brandId,
    brand,
    warrantyPeriodMonths,
    warrantyPeriodKm,
    paidServiceWindowDays,
    disclaimerNote,
    conditions,
    source,
    lastVerified,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WarrantyRuleRow &&
          other.brandId == this.brandId &&
          other.brand == this.brand &&
          other.warrantyPeriodMonths == this.warrantyPeriodMonths &&
          other.warrantyPeriodKm == this.warrantyPeriodKm &&
          other.paidServiceWindowDays == this.paidServiceWindowDays &&
          other.disclaimerNote == this.disclaimerNote &&
          other.conditions == this.conditions &&
          other.source == this.source &&
          other.lastVerified == this.lastVerified);
}

class WarrantyRulesCompanion extends UpdateCompanion<WarrantyRuleRow> {
  final Value<String> brandId;
  final Value<String> brand;
  final Value<int?> warrantyPeriodMonths;
  final Value<int?> warrantyPeriodKm;
  final Value<int?> paidServiceWindowDays;
  final Value<String> disclaimerNote;
  final Value<List<dynamic>> conditions;
  final Value<Map<String, dynamic>> source;
  final Value<String> lastVerified;
  final Value<int> rowid;
  const WarrantyRulesCompanion({
    this.brandId = const Value.absent(),
    this.brand = const Value.absent(),
    this.warrantyPeriodMonths = const Value.absent(),
    this.warrantyPeriodKm = const Value.absent(),
    this.paidServiceWindowDays = const Value.absent(),
    this.disclaimerNote = const Value.absent(),
    this.conditions = const Value.absent(),
    this.source = const Value.absent(),
    this.lastVerified = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WarrantyRulesCompanion.insert({
    required String brandId,
    required String brand,
    this.warrantyPeriodMonths = const Value.absent(),
    this.warrantyPeriodKm = const Value.absent(),
    this.paidServiceWindowDays = const Value.absent(),
    required String disclaimerNote,
    required List<dynamic> conditions,
    required Map<String, dynamic> source,
    required String lastVerified,
    this.rowid = const Value.absent(),
  }) : brandId = Value(brandId),
       brand = Value(brand),
       disclaimerNote = Value(disclaimerNote),
       conditions = Value(conditions),
       source = Value(source),
       lastVerified = Value(lastVerified);
  static Insertable<WarrantyRuleRow> custom({
    Expression<String>? brandId,
    Expression<String>? brand,
    Expression<int>? warrantyPeriodMonths,
    Expression<int>? warrantyPeriodKm,
    Expression<int>? paidServiceWindowDays,
    Expression<String>? disclaimerNote,
    Expression<String>? conditions,
    Expression<String>? source,
    Expression<String>? lastVerified,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (brandId != null) 'brand_id': brandId,
      if (brand != null) 'brand': brand,
      if (warrantyPeriodMonths != null)
        'warranty_period_months': warrantyPeriodMonths,
      if (warrantyPeriodKm != null) 'warranty_period_km': warrantyPeriodKm,
      if (paidServiceWindowDays != null)
        'paid_service_window_days': paidServiceWindowDays,
      if (disclaimerNote != null) 'disclaimer_note': disclaimerNote,
      if (conditions != null) 'conditions': conditions,
      if (source != null) 'source': source,
      if (lastVerified != null) 'last_verified': lastVerified,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WarrantyRulesCompanion copyWith({
    Value<String>? brandId,
    Value<String>? brand,
    Value<int?>? warrantyPeriodMonths,
    Value<int?>? warrantyPeriodKm,
    Value<int?>? paidServiceWindowDays,
    Value<String>? disclaimerNote,
    Value<List<dynamic>>? conditions,
    Value<Map<String, dynamic>>? source,
    Value<String>? lastVerified,
    Value<int>? rowid,
  }) {
    return WarrantyRulesCompanion(
      brandId: brandId ?? this.brandId,
      brand: brand ?? this.brand,
      warrantyPeriodMonths: warrantyPeriodMonths ?? this.warrantyPeriodMonths,
      warrantyPeriodKm: warrantyPeriodKm ?? this.warrantyPeriodKm,
      paidServiceWindowDays:
          paidServiceWindowDays ?? this.paidServiceWindowDays,
      disclaimerNote: disclaimerNote ?? this.disclaimerNote,
      conditions: conditions ?? this.conditions,
      source: source ?? this.source,
      lastVerified: lastVerified ?? this.lastVerified,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (brandId.present) {
      map['brand_id'] = Variable<String>(brandId.value);
    }
    if (brand.present) {
      map['brand'] = Variable<String>(brand.value);
    }
    if (warrantyPeriodMonths.present) {
      map['warranty_period_months'] = Variable<int>(warrantyPeriodMonths.value);
    }
    if (warrantyPeriodKm.present) {
      map['warranty_period_km'] = Variable<int>(warrantyPeriodKm.value);
    }
    if (paidServiceWindowDays.present) {
      map['paid_service_window_days'] = Variable<int>(
        paidServiceWindowDays.value,
      );
    }
    if (disclaimerNote.present) {
      map['disclaimer_note'] = Variable<String>(disclaimerNote.value);
    }
    if (conditions.present) {
      map['conditions'] = Variable<String>(
        $WarrantyRulesTable.$converterconditions.toSql(conditions.value),
      );
    }
    if (source.present) {
      map['source'] = Variable<String>(
        $WarrantyRulesTable.$convertersource.toSql(source.value),
      );
    }
    if (lastVerified.present) {
      map['last_verified'] = Variable<String>(lastVerified.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WarrantyRulesCompanion(')
          ..write('brandId: $brandId, ')
          ..write('brand: $brand, ')
          ..write('warrantyPeriodMonths: $warrantyPeriodMonths, ')
          ..write('warrantyPeriodKm: $warrantyPeriodKm, ')
          ..write('paidServiceWindowDays: $paidServiceWindowDays, ')
          ..write('disclaimerNote: $disclaimerNote, ')
          ..write('conditions: $conditions, ')
          ..write('source: $source, ')
          ..write('lastVerified: $lastVerified, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UnresolvedBikeCapturesTable extends UnresolvedBikeCaptures
    with TableInfo<$UnresolvedBikeCapturesTable, UnresolvedBikeCaptureRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UnresolvedBikeCapturesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _brandMeta = const VerificationMeta('brand');
  @override
  late final GeneratedColumn<String> brand = GeneratedColumn<String>(
    'brand',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
    'model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _variantMeta = const VerificationMeta(
    'variant',
  );
  @override
  late final GeneratedColumn<String> variant = GeneratedColumn<String>(
    'variant',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _requestedVariantMeta = const VerificationMeta(
    'requestedVariant',
  );
  @override
  late final GeneratedColumn<String> requestedVariant = GeneratedColumn<String>(
    'requested_variant',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _selectedYearMeta = const VerificationMeta(
    'selectedYear',
  );
  @override
  late final GeneratedColumn<int> selectedYear = GeneratedColumn<int>(
    'selected_year',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displacementMeta = const VerificationMeta(
    'displacement',
  );
  @override
  late final GeneratedColumn<double> displacement = GeneratedColumn<double>(
    'displacement',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _vehicleIdMeta = const VerificationMeta(
    'vehicleId',
  );
  @override
  late final GeneratedColumn<String> vehicleId = GeneratedColumn<String>(
    'vehicle_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resolvedAtMeta = const VerificationMeta(
    'resolvedAt',
  );
  @override
  late final GeneratedColumn<DateTime> resolvedAt = GeneratedColumn<DateTime>(
    'resolved_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    brand,
    model,
    variant,
    requestedVariant,
    selectedYear,
    displacement,
    status,
    vehicleId,
    resolvedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'unresolved_bike_captures';
  @override
  VerificationContext validateIntegrity(
    Insertable<UnresolvedBikeCaptureRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('brand')) {
      context.handle(
        _brandMeta,
        brand.isAcceptableOrUnknown(data['brand']!, _brandMeta),
      );
    } else if (isInserting) {
      context.missing(_brandMeta);
    }
    if (data.containsKey('model')) {
      context.handle(
        _modelMeta,
        model.isAcceptableOrUnknown(data['model']!, _modelMeta),
      );
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('variant')) {
      context.handle(
        _variantMeta,
        variant.isAcceptableOrUnknown(data['variant']!, _variantMeta),
      );
    } else if (isInserting) {
      context.missing(_variantMeta);
    }
    if (data.containsKey('requested_variant')) {
      context.handle(
        _requestedVariantMeta,
        requestedVariant.isAcceptableOrUnknown(
          data['requested_variant']!,
          _requestedVariantMeta,
        ),
      );
    }
    if (data.containsKey('selected_year')) {
      context.handle(
        _selectedYearMeta,
        selectedYear.isAcceptableOrUnknown(
          data['selected_year']!,
          _selectedYearMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_selectedYearMeta);
    }
    if (data.containsKey('displacement')) {
      context.handle(
        _displacementMeta,
        displacement.isAcceptableOrUnknown(
          data['displacement']!,
          _displacementMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('vehicle_id')) {
      context.handle(
        _vehicleIdMeta,
        vehicleId.isAcceptableOrUnknown(data['vehicle_id']!, _vehicleIdMeta),
      );
    }
    if (data.containsKey('resolved_at')) {
      context.handle(
        _resolvedAtMeta,
        resolvedAt.isAcceptableOrUnknown(data['resolved_at']!, _resolvedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UnresolvedBikeCaptureRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UnresolvedBikeCaptureRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      brand: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}brand'],
      )!,
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model'],
      )!,
      variant: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variant'],
      )!,
      requestedVariant: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}requested_variant'],
      ),
      selectedYear: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}selected_year'],
      )!,
      displacement: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}displacement'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      vehicleId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}vehicle_id'],
      ),
      resolvedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}resolved_at'],
      ),
    );
  }

  @override
  $UnresolvedBikeCapturesTable createAlias(String alias) {
    return $UnresolvedBikeCapturesTable(attachedDatabase, alias);
  }
}

class UnresolvedBikeCaptureRow extends DataClass
    implements Insertable<UnresolvedBikeCaptureRow> {
  final int id;

  /// Exactly what the rider supplied, preserved even when the catalog has no
  /// such brand or model. Never replaced with null.
  final String brand;
  final String model;

  /// The effective, canonical variant -- `Standard` when Section 2's fallback
  /// fired.
  final String variant;

  /// The rider's original non-Standard variant, set only when the fallback
  /// fired, null otherwise.
  final String? requestedVariant;
  final int selectedYear;

  /// The canonical catalog displacement, or null for "I don't know".
  final double? displacement;
  final String status;

  /// Null while unresolved, and the real resolved id afterwards. Never a
  /// fabricated value -- the CHECK below is what makes that a database rule
  /// rather than a convention.
  final String? vehicleId;
  final DateTime? resolvedAt;
  const UnresolvedBikeCaptureRow({
    required this.id,
    required this.brand,
    required this.model,
    required this.variant,
    this.requestedVariant,
    required this.selectedYear,
    this.displacement,
    required this.status,
    this.vehicleId,
    this.resolvedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['brand'] = Variable<String>(brand);
    map['model'] = Variable<String>(model);
    map['variant'] = Variable<String>(variant);
    if (!nullToAbsent || requestedVariant != null) {
      map['requested_variant'] = Variable<String>(requestedVariant);
    }
    map['selected_year'] = Variable<int>(selectedYear);
    if (!nullToAbsent || displacement != null) {
      map['displacement'] = Variable<double>(displacement);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || vehicleId != null) {
      map['vehicle_id'] = Variable<String>(vehicleId);
    }
    if (!nullToAbsent || resolvedAt != null) {
      map['resolved_at'] = Variable<DateTime>(resolvedAt);
    }
    return map;
  }

  UnresolvedBikeCapturesCompanion toCompanion(bool nullToAbsent) {
    return UnresolvedBikeCapturesCompanion(
      id: Value(id),
      brand: Value(brand),
      model: Value(model),
      variant: Value(variant),
      requestedVariant: requestedVariant == null && nullToAbsent
          ? const Value.absent()
          : Value(requestedVariant),
      selectedYear: Value(selectedYear),
      displacement: displacement == null && nullToAbsent
          ? const Value.absent()
          : Value(displacement),
      status: Value(status),
      vehicleId: vehicleId == null && nullToAbsent
          ? const Value.absent()
          : Value(vehicleId),
      resolvedAt: resolvedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedAt),
    );
  }

  factory UnresolvedBikeCaptureRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UnresolvedBikeCaptureRow(
      id: serializer.fromJson<int>(json['id']),
      brand: serializer.fromJson<String>(json['brand']),
      model: serializer.fromJson<String>(json['model']),
      variant: serializer.fromJson<String>(json['variant']),
      requestedVariant: serializer.fromJson<String?>(json['requestedVariant']),
      selectedYear: serializer.fromJson<int>(json['selectedYear']),
      displacement: serializer.fromJson<double?>(json['displacement']),
      status: serializer.fromJson<String>(json['status']),
      vehicleId: serializer.fromJson<String?>(json['vehicleId']),
      resolvedAt: serializer.fromJson<DateTime?>(json['resolvedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'brand': serializer.toJson<String>(brand),
      'model': serializer.toJson<String>(model),
      'variant': serializer.toJson<String>(variant),
      'requestedVariant': serializer.toJson<String?>(requestedVariant),
      'selectedYear': serializer.toJson<int>(selectedYear),
      'displacement': serializer.toJson<double?>(displacement),
      'status': serializer.toJson<String>(status),
      'vehicleId': serializer.toJson<String?>(vehicleId),
      'resolvedAt': serializer.toJson<DateTime?>(resolvedAt),
    };
  }

  UnresolvedBikeCaptureRow copyWith({
    int? id,
    String? brand,
    String? model,
    String? variant,
    Value<String?> requestedVariant = const Value.absent(),
    int? selectedYear,
    Value<double?> displacement = const Value.absent(),
    String? status,
    Value<String?> vehicleId = const Value.absent(),
    Value<DateTime?> resolvedAt = const Value.absent(),
  }) => UnresolvedBikeCaptureRow(
    id: id ?? this.id,
    brand: brand ?? this.brand,
    model: model ?? this.model,
    variant: variant ?? this.variant,
    requestedVariant: requestedVariant.present
        ? requestedVariant.value
        : this.requestedVariant,
    selectedYear: selectedYear ?? this.selectedYear,
    displacement: displacement.present ? displacement.value : this.displacement,
    status: status ?? this.status,
    vehicleId: vehicleId.present ? vehicleId.value : this.vehicleId,
    resolvedAt: resolvedAt.present ? resolvedAt.value : this.resolvedAt,
  );
  UnresolvedBikeCaptureRow copyWithCompanion(
    UnresolvedBikeCapturesCompanion data,
  ) {
    return UnresolvedBikeCaptureRow(
      id: data.id.present ? data.id.value : this.id,
      brand: data.brand.present ? data.brand.value : this.brand,
      model: data.model.present ? data.model.value : this.model,
      variant: data.variant.present ? data.variant.value : this.variant,
      requestedVariant: data.requestedVariant.present
          ? data.requestedVariant.value
          : this.requestedVariant,
      selectedYear: data.selectedYear.present
          ? data.selectedYear.value
          : this.selectedYear,
      displacement: data.displacement.present
          ? data.displacement.value
          : this.displacement,
      status: data.status.present ? data.status.value : this.status,
      vehicleId: data.vehicleId.present ? data.vehicleId.value : this.vehicleId,
      resolvedAt: data.resolvedAt.present
          ? data.resolvedAt.value
          : this.resolvedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UnresolvedBikeCaptureRow(')
          ..write('id: $id, ')
          ..write('brand: $brand, ')
          ..write('model: $model, ')
          ..write('variant: $variant, ')
          ..write('requestedVariant: $requestedVariant, ')
          ..write('selectedYear: $selectedYear, ')
          ..write('displacement: $displacement, ')
          ..write('status: $status, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('resolvedAt: $resolvedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    brand,
    model,
    variant,
    requestedVariant,
    selectedYear,
    displacement,
    status,
    vehicleId,
    resolvedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UnresolvedBikeCaptureRow &&
          other.id == this.id &&
          other.brand == this.brand &&
          other.model == this.model &&
          other.variant == this.variant &&
          other.requestedVariant == this.requestedVariant &&
          other.selectedYear == this.selectedYear &&
          other.displacement == this.displacement &&
          other.status == this.status &&
          other.vehicleId == this.vehicleId &&
          other.resolvedAt == this.resolvedAt);
}

class UnresolvedBikeCapturesCompanion
    extends UpdateCompanion<UnresolvedBikeCaptureRow> {
  final Value<int> id;
  final Value<String> brand;
  final Value<String> model;
  final Value<String> variant;
  final Value<String?> requestedVariant;
  final Value<int> selectedYear;
  final Value<double?> displacement;
  final Value<String> status;
  final Value<String?> vehicleId;
  final Value<DateTime?> resolvedAt;
  const UnresolvedBikeCapturesCompanion({
    this.id = const Value.absent(),
    this.brand = const Value.absent(),
    this.model = const Value.absent(),
    this.variant = const Value.absent(),
    this.requestedVariant = const Value.absent(),
    this.selectedYear = const Value.absent(),
    this.displacement = const Value.absent(),
    this.status = const Value.absent(),
    this.vehicleId = const Value.absent(),
    this.resolvedAt = const Value.absent(),
  });
  UnresolvedBikeCapturesCompanion.insert({
    this.id = const Value.absent(),
    required String brand,
    required String model,
    required String variant,
    this.requestedVariant = const Value.absent(),
    required int selectedYear,
    this.displacement = const Value.absent(),
    required String status,
    this.vehicleId = const Value.absent(),
    this.resolvedAt = const Value.absent(),
  }) : brand = Value(brand),
       model = Value(model),
       variant = Value(variant),
       selectedYear = Value(selectedYear),
       status = Value(status);
  static Insertable<UnresolvedBikeCaptureRow> custom({
    Expression<int>? id,
    Expression<String>? brand,
    Expression<String>? model,
    Expression<String>? variant,
    Expression<String>? requestedVariant,
    Expression<int>? selectedYear,
    Expression<double>? displacement,
    Expression<String>? status,
    Expression<String>? vehicleId,
    Expression<DateTime>? resolvedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (brand != null) 'brand': brand,
      if (model != null) 'model': model,
      if (variant != null) 'variant': variant,
      if (requestedVariant != null) 'requested_variant': requestedVariant,
      if (selectedYear != null) 'selected_year': selectedYear,
      if (displacement != null) 'displacement': displacement,
      if (status != null) 'status': status,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (resolvedAt != null) 'resolved_at': resolvedAt,
    });
  }

  UnresolvedBikeCapturesCompanion copyWith({
    Value<int>? id,
    Value<String>? brand,
    Value<String>? model,
    Value<String>? variant,
    Value<String?>? requestedVariant,
    Value<int>? selectedYear,
    Value<double?>? displacement,
    Value<String>? status,
    Value<String?>? vehicleId,
    Value<DateTime?>? resolvedAt,
  }) {
    return UnresolvedBikeCapturesCompanion(
      id: id ?? this.id,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      variant: variant ?? this.variant,
      requestedVariant: requestedVariant ?? this.requestedVariant,
      selectedYear: selectedYear ?? this.selectedYear,
      displacement: displacement ?? this.displacement,
      status: status ?? this.status,
      vehicleId: vehicleId ?? this.vehicleId,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (brand.present) {
      map['brand'] = Variable<String>(brand.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (variant.present) {
      map['variant'] = Variable<String>(variant.value);
    }
    if (requestedVariant.present) {
      map['requested_variant'] = Variable<String>(requestedVariant.value);
    }
    if (selectedYear.present) {
      map['selected_year'] = Variable<int>(selectedYear.value);
    }
    if (displacement.present) {
      map['displacement'] = Variable<double>(displacement.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (vehicleId.present) {
      map['vehicle_id'] = Variable<String>(vehicleId.value);
    }
    if (resolvedAt.present) {
      map['resolved_at'] = Variable<DateTime>(resolvedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UnresolvedBikeCapturesCompanion(')
          ..write('id: $id, ')
          ..write('brand: $brand, ')
          ..write('model: $model, ')
          ..write('variant: $variant, ')
          ..write('requestedVariant: $requestedVariant, ')
          ..write('selectedYear: $selectedYear, ')
          ..write('displacement: $displacement, ')
          ..write('status: $status, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('resolvedAt: $resolvedAt')
          ..write(')'))
        .toString();
  }
}

class $FillUpsTable extends FillUps with TableInfo<$FillUpsTable, FillUpRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FillUpsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bikeIdMeta = const VerificationMeta('bikeId');
  @override
  late final GeneratedColumn<String> bikeId = GeneratedColumn<String>(
    'bike_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<DateTime> timestamp = GeneratedColumn<DateTime>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _litresMeta = const VerificationMeta('litres');
  @override
  late final GeneratedColumn<double> litres = GeneratedColumn<double>(
    'litres',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _odometerKmMeta = const VerificationMeta(
    'odometerKm',
  );
  @override
  late final GeneratedColumn<int> odometerKm = GeneratedColumn<int>(
    'odometer_km',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isFullTankMeta = const VerificationMeta(
    'isFullTank',
  );
  @override
  late final GeneratedColumn<bool> isFullTank = GeneratedColumn<bool>(
    'is_full_tank',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_full_tank" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _odometerWasResetMeta = const VerificationMeta(
    'odometerWasReset',
  );
  @override
  late final GeneratedColumn<bool> odometerWasReset = GeneratedColumn<bool>(
    'odometer_was_reset',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("odometer_was_reset" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _costInrMeta = const VerificationMeta(
    'costInr',
  );
  @override
  late final GeneratedColumn<double> costInr = GeneratedColumn<double>(
    'cost_inr',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ocrConfidenceMeta = const VerificationMeta(
    'ocrConfidence',
  );
  @override
  late final GeneratedColumn<double> ocrConfidence = GeneratedColumn<double>(
    'ocr_confidence',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _wasManuallyCorrectedMeta =
      const VerificationMeta('wasManuallyCorrected');
  @override
  late final GeneratedColumn<bool> wasManuallyCorrected = GeneratedColumn<bool>(
    'was_manually_corrected',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("was_manually_corrected" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<dynamic>, String>
  correctedFields = GeneratedColumn<String>(
    'corrected_fields',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  ).withConverter<List<dynamic>>($FillUpsTable.$convertercorrectedFields);
  static const VerificationMeta _odometerPhotoUrlMeta = const VerificationMeta(
    'odometerPhotoUrl',
  );
  @override
  late final GeneratedColumn<String> odometerPhotoUrl = GeneratedColumn<String>(
    'odometer_photo_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pumpMeterPhotoUrlMeta = const VerificationMeta(
    'pumpMeterPhotoUrl',
  );
  @override
  late final GeneratedColumn<String> pumpMeterPhotoUrl =
      GeneratedColumn<String>(
        'pump_meter_photo_url',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _odometerOcrRawTextMeta =
      const VerificationMeta('odometerOcrRawText');
  @override
  late final GeneratedColumn<String> odometerOcrRawText =
      GeneratedColumn<String>(
        'odometer_ocr_raw_text',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _pumpMeterOcrRawTextMeta =
      const VerificationMeta('pumpMeterOcrRawText');
  @override
  late final GeneratedColumn<String> pumpMeterOcrRawText =
      GeneratedColumn<String>(
        'pump_meter_ocr_raw_text',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _pendingSyncMeta = const VerificationMeta(
    'pendingSync',
  );
  @override
  late final GeneratedColumn<bool> pendingSync = GeneratedColumn<bool>(
    'pending_sync',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pending_sync" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authoritativeUpdatedAtMeta =
      const VerificationMeta('authoritativeUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> authoritativeUpdatedAt =
      GeneratedColumn<DateTime>(
        'authoritative_updated_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    bikeId,
    timestamp,
    litres,
    odometerKm,
    isFullTank,
    odometerWasReset,
    costInr,
    ocrConfidence,
    wasManuallyCorrected,
    correctedFields,
    odometerPhotoUrl,
    pumpMeterPhotoUrl,
    odometerOcrRawText,
    pumpMeterOcrRawText,
    pendingSync,
    updatedAt,
    authoritativeUpdatedAt,
    retryCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fill_ups';
  @override
  VerificationContext validateIntegrity(
    Insertable<FillUpRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('bike_id')) {
      context.handle(
        _bikeIdMeta,
        bikeId.isAcceptableOrUnknown(data['bike_id']!, _bikeIdMeta),
      );
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('litres')) {
      context.handle(
        _litresMeta,
        litres.isAcceptableOrUnknown(data['litres']!, _litresMeta),
      );
    } else if (isInserting) {
      context.missing(_litresMeta);
    }
    if (data.containsKey('odometer_km')) {
      context.handle(
        _odometerKmMeta,
        odometerKm.isAcceptableOrUnknown(data['odometer_km']!, _odometerKmMeta),
      );
    } else if (isInserting) {
      context.missing(_odometerKmMeta);
    }
    if (data.containsKey('is_full_tank')) {
      context.handle(
        _isFullTankMeta,
        isFullTank.isAcceptableOrUnknown(
          data['is_full_tank']!,
          _isFullTankMeta,
        ),
      );
    }
    if (data.containsKey('odometer_was_reset')) {
      context.handle(
        _odometerWasResetMeta,
        odometerWasReset.isAcceptableOrUnknown(
          data['odometer_was_reset']!,
          _odometerWasResetMeta,
        ),
      );
    }
    if (data.containsKey('cost_inr')) {
      context.handle(
        _costInrMeta,
        costInr.isAcceptableOrUnknown(data['cost_inr']!, _costInrMeta),
      );
    }
    if (data.containsKey('ocr_confidence')) {
      context.handle(
        _ocrConfidenceMeta,
        ocrConfidence.isAcceptableOrUnknown(
          data['ocr_confidence']!,
          _ocrConfidenceMeta,
        ),
      );
    }
    if (data.containsKey('was_manually_corrected')) {
      context.handle(
        _wasManuallyCorrectedMeta,
        wasManuallyCorrected.isAcceptableOrUnknown(
          data['was_manually_corrected']!,
          _wasManuallyCorrectedMeta,
        ),
      );
    }
    if (data.containsKey('odometer_photo_url')) {
      context.handle(
        _odometerPhotoUrlMeta,
        odometerPhotoUrl.isAcceptableOrUnknown(
          data['odometer_photo_url']!,
          _odometerPhotoUrlMeta,
        ),
      );
    }
    if (data.containsKey('pump_meter_photo_url')) {
      context.handle(
        _pumpMeterPhotoUrlMeta,
        pumpMeterPhotoUrl.isAcceptableOrUnknown(
          data['pump_meter_photo_url']!,
          _pumpMeterPhotoUrlMeta,
        ),
      );
    }
    if (data.containsKey('odometer_ocr_raw_text')) {
      context.handle(
        _odometerOcrRawTextMeta,
        odometerOcrRawText.isAcceptableOrUnknown(
          data['odometer_ocr_raw_text']!,
          _odometerOcrRawTextMeta,
        ),
      );
    }
    if (data.containsKey('pump_meter_ocr_raw_text')) {
      context.handle(
        _pumpMeterOcrRawTextMeta,
        pumpMeterOcrRawText.isAcceptableOrUnknown(
          data['pump_meter_ocr_raw_text']!,
          _pumpMeterOcrRawTextMeta,
        ),
      );
    }
    if (data.containsKey('pending_sync')) {
      context.handle(
        _pendingSyncMeta,
        pendingSync.isAcceptableOrUnknown(
          data['pending_sync']!,
          _pendingSyncMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('authoritative_updated_at')) {
      context.handle(
        _authoritativeUpdatedAtMeta,
        authoritativeUpdatedAt.isAcceptableOrUnknown(
          data['authoritative_updated_at']!,
          _authoritativeUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FillUpRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FillUpRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      bikeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bike_id'],
      ),
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}timestamp'],
      )!,
      litres: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}litres'],
      )!,
      odometerKm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}odometer_km'],
      )!,
      isFullTank: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_full_tank'],
      )!,
      odometerWasReset: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}odometer_was_reset'],
      )!,
      costInr: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}cost_inr'],
      ),
      ocrConfidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}ocr_confidence'],
      ),
      wasManuallyCorrected: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}was_manually_corrected'],
      )!,
      correctedFields: $FillUpsTable.$convertercorrectedFields.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}corrected_fields'],
        )!,
      ),
      odometerPhotoUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}odometer_photo_url'],
      ),
      pumpMeterPhotoUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pump_meter_photo_url'],
      ),
      odometerOcrRawText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}odometer_ocr_raw_text'],
      ),
      pumpMeterOcrRawText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pump_meter_ocr_raw_text'],
      ),
      pendingSync: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pending_sync'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      authoritativeUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}authoritative_updated_at'],
      ),
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
    );
  }

  @override
  $FillUpsTable createAlias(String alias) {
    return $FillUpsTable(attachedDatabase, alias);
  }

  static TypeConverter<List<dynamic>, String> $convertercorrectedFields =
      const JsonListConverter();
}

class FillUpRow extends DataClass implements Insertable<FillUpRow> {
  /// UUID v4 generated locally at creation. Immutable primary key and the
  /// Firestore document ID used for idempotent sync retries.
  final String id;

  /// The bike this fill-up belongs to (T-304 Slice 1, T-304 D1).
  ///
  /// Nullable: rows written before this column existed (schema v6 and
  /// earlier) read back as NULL, which means *unattributed* — never silently
  /// assigned to the active/default bike and never fabricated. Every row
  /// written from v7 on carries the bikeId the repository's create() already
  /// receives as a required parameter. The queue parentPath already carried
  /// the same value; this column makes it readable locally after the queue
  /// row is drained.
  final String? bikeId;

  /// When the fill-up occurred. Stored as a Drift DateTime (epoch ms).
  final DateTime timestamp;

  /// Volume added, in litres. British spelling is canonical throughout the
  /// codebase (see FillUp domain model and firestore.rules).
  final double litres;

  /// Odometer reading in km at the time of the fill-up.
  final int odometerKm;

  /// Whether the tank was filled to full. Defaults false (fail-safe: an
  /// unknown state is excluded from km/l arithmetic).
  final bool isFullTank;

  /// T-202: true when the rider recorded that the odometer was reset, rolled
  /// over, or replaced at this fill-up. Non-nullable, defaults false. It is the
  /// only signal separating a legitimate reset (stored, anchors a new odometer
  /// series) from a rejected decreasing reading — mileage is never computed
  /// across the boundary.
  final bool odometerWasReset;

  /// Total cost in Indian Rupees. Null when not recorded.
  final double? costInr;

  /// OCR confidence score (0.0–1.0). Null for hand-entered fill-ups.
  final double? ocrConfidence;

  /// Whether the rider manually corrected an OCR suggestion.
  final bool wasManuallyCorrected;

  /// JSON-encoded list of field names the rider corrected.
  final List<dynamic> correctedFields;
  final String? odometerPhotoUrl;
  final String? pumpMeterPhotoUrl;
  final String? odometerOcrRawText;
  final String? pumpMeterOcrRawText;

  /// True until the row has been successfully pushed to Firestore.
  /// New rows start pending; cleared after a confirmed server write.
  final bool pendingSync;

  /// Client-side last-write timestamp. Set at local commit; not updated on
  /// push. Distinct from the Firestore server timestamp (syncedAt) that the
  /// push worker will record once the row lands.
  final DateTime updatedAt;

  /// Authoritative backend timestamp (T-301 D301-1). Written ONLY from a
  /// successful BackendSyncWriter response, inside the same transaction
  /// that acknowledges the queue row. Null until the first backend push:
  /// pre-T-301 rows and never-pushed rows have no authoritative time.
  /// Never generated from the device clock; never sent to the backend.
  /// Stored at SQLite second precision like every other dateTime() column;
  /// sub-second ties break by document id at pull time.
  final DateTime? authoritativeUpdatedAt;

  /// How many push attempts have been made for this row.
  final int retryCount;
  const FillUpRow({
    required this.id,
    this.bikeId,
    required this.timestamp,
    required this.litres,
    required this.odometerKm,
    required this.isFullTank,
    required this.odometerWasReset,
    this.costInr,
    this.ocrConfidence,
    required this.wasManuallyCorrected,
    required this.correctedFields,
    this.odometerPhotoUrl,
    this.pumpMeterPhotoUrl,
    this.odometerOcrRawText,
    this.pumpMeterOcrRawText,
    required this.pendingSync,
    required this.updatedAt,
    this.authoritativeUpdatedAt,
    required this.retryCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || bikeId != null) {
      map['bike_id'] = Variable<String>(bikeId);
    }
    map['timestamp'] = Variable<DateTime>(timestamp);
    map['litres'] = Variable<double>(litres);
    map['odometer_km'] = Variable<int>(odometerKm);
    map['is_full_tank'] = Variable<bool>(isFullTank);
    map['odometer_was_reset'] = Variable<bool>(odometerWasReset);
    if (!nullToAbsent || costInr != null) {
      map['cost_inr'] = Variable<double>(costInr);
    }
    if (!nullToAbsent || ocrConfidence != null) {
      map['ocr_confidence'] = Variable<double>(ocrConfidence);
    }
    map['was_manually_corrected'] = Variable<bool>(wasManuallyCorrected);
    {
      map['corrected_fields'] = Variable<String>(
        $FillUpsTable.$convertercorrectedFields.toSql(correctedFields),
      );
    }
    if (!nullToAbsent || odometerPhotoUrl != null) {
      map['odometer_photo_url'] = Variable<String>(odometerPhotoUrl);
    }
    if (!nullToAbsent || pumpMeterPhotoUrl != null) {
      map['pump_meter_photo_url'] = Variable<String>(pumpMeterPhotoUrl);
    }
    if (!nullToAbsent || odometerOcrRawText != null) {
      map['odometer_ocr_raw_text'] = Variable<String>(odometerOcrRawText);
    }
    if (!nullToAbsent || pumpMeterOcrRawText != null) {
      map['pump_meter_ocr_raw_text'] = Variable<String>(pumpMeterOcrRawText);
    }
    map['pending_sync'] = Variable<bool>(pendingSync);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || authoritativeUpdatedAt != null) {
      map['authoritative_updated_at'] = Variable<DateTime>(
        authoritativeUpdatedAt,
      );
    }
    map['retry_count'] = Variable<int>(retryCount);
    return map;
  }

  FillUpsCompanion toCompanion(bool nullToAbsent) {
    return FillUpsCompanion(
      id: Value(id),
      bikeId: bikeId == null && nullToAbsent
          ? const Value.absent()
          : Value(bikeId),
      timestamp: Value(timestamp),
      litres: Value(litres),
      odometerKm: Value(odometerKm),
      isFullTank: Value(isFullTank),
      odometerWasReset: Value(odometerWasReset),
      costInr: costInr == null && nullToAbsent
          ? const Value.absent()
          : Value(costInr),
      ocrConfidence: ocrConfidence == null && nullToAbsent
          ? const Value.absent()
          : Value(ocrConfidence),
      wasManuallyCorrected: Value(wasManuallyCorrected),
      correctedFields: Value(correctedFields),
      odometerPhotoUrl: odometerPhotoUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(odometerPhotoUrl),
      pumpMeterPhotoUrl: pumpMeterPhotoUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(pumpMeterPhotoUrl),
      odometerOcrRawText: odometerOcrRawText == null && nullToAbsent
          ? const Value.absent()
          : Value(odometerOcrRawText),
      pumpMeterOcrRawText: pumpMeterOcrRawText == null && nullToAbsent
          ? const Value.absent()
          : Value(pumpMeterOcrRawText),
      pendingSync: Value(pendingSync),
      updatedAt: Value(updatedAt),
      authoritativeUpdatedAt: authoritativeUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(authoritativeUpdatedAt),
      retryCount: Value(retryCount),
    );
  }

  factory FillUpRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FillUpRow(
      id: serializer.fromJson<String>(json['id']),
      bikeId: serializer.fromJson<String?>(json['bikeId']),
      timestamp: serializer.fromJson<DateTime>(json['timestamp']),
      litres: serializer.fromJson<double>(json['litres']),
      odometerKm: serializer.fromJson<int>(json['odometerKm']),
      isFullTank: serializer.fromJson<bool>(json['isFullTank']),
      odometerWasReset: serializer.fromJson<bool>(json['odometerWasReset']),
      costInr: serializer.fromJson<double?>(json['costInr']),
      ocrConfidence: serializer.fromJson<double?>(json['ocrConfidence']),
      wasManuallyCorrected: serializer.fromJson<bool>(
        json['wasManuallyCorrected'],
      ),
      correctedFields: serializer.fromJson<List<dynamic>>(
        json['correctedFields'],
      ),
      odometerPhotoUrl: serializer.fromJson<String?>(json['odometerPhotoUrl']),
      pumpMeterPhotoUrl: serializer.fromJson<String?>(
        json['pumpMeterPhotoUrl'],
      ),
      odometerOcrRawText: serializer.fromJson<String?>(
        json['odometerOcrRawText'],
      ),
      pumpMeterOcrRawText: serializer.fromJson<String?>(
        json['pumpMeterOcrRawText'],
      ),
      pendingSync: serializer.fromJson<bool>(json['pendingSync']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      authoritativeUpdatedAt: serializer.fromJson<DateTime?>(
        json['authoritativeUpdatedAt'],
      ),
      retryCount: serializer.fromJson<int>(json['retryCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'bikeId': serializer.toJson<String?>(bikeId),
      'timestamp': serializer.toJson<DateTime>(timestamp),
      'litres': serializer.toJson<double>(litres),
      'odometerKm': serializer.toJson<int>(odometerKm),
      'isFullTank': serializer.toJson<bool>(isFullTank),
      'odometerWasReset': serializer.toJson<bool>(odometerWasReset),
      'costInr': serializer.toJson<double?>(costInr),
      'ocrConfidence': serializer.toJson<double?>(ocrConfidence),
      'wasManuallyCorrected': serializer.toJson<bool>(wasManuallyCorrected),
      'correctedFields': serializer.toJson<List<dynamic>>(correctedFields),
      'odometerPhotoUrl': serializer.toJson<String?>(odometerPhotoUrl),
      'pumpMeterPhotoUrl': serializer.toJson<String?>(pumpMeterPhotoUrl),
      'odometerOcrRawText': serializer.toJson<String?>(odometerOcrRawText),
      'pumpMeterOcrRawText': serializer.toJson<String?>(pumpMeterOcrRawText),
      'pendingSync': serializer.toJson<bool>(pendingSync),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'authoritativeUpdatedAt': serializer.toJson<DateTime?>(
        authoritativeUpdatedAt,
      ),
      'retryCount': serializer.toJson<int>(retryCount),
    };
  }

  FillUpRow copyWith({
    String? id,
    Value<String?> bikeId = const Value.absent(),
    DateTime? timestamp,
    double? litres,
    int? odometerKm,
    bool? isFullTank,
    bool? odometerWasReset,
    Value<double?> costInr = const Value.absent(),
    Value<double?> ocrConfidence = const Value.absent(),
    bool? wasManuallyCorrected,
    List<dynamic>? correctedFields,
    Value<String?> odometerPhotoUrl = const Value.absent(),
    Value<String?> pumpMeterPhotoUrl = const Value.absent(),
    Value<String?> odometerOcrRawText = const Value.absent(),
    Value<String?> pumpMeterOcrRawText = const Value.absent(),
    bool? pendingSync,
    DateTime? updatedAt,
    Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
    int? retryCount,
  }) => FillUpRow(
    id: id ?? this.id,
    bikeId: bikeId.present ? bikeId.value : this.bikeId,
    timestamp: timestamp ?? this.timestamp,
    litres: litres ?? this.litres,
    odometerKm: odometerKm ?? this.odometerKm,
    isFullTank: isFullTank ?? this.isFullTank,
    odometerWasReset: odometerWasReset ?? this.odometerWasReset,
    costInr: costInr.present ? costInr.value : this.costInr,
    ocrConfidence: ocrConfidence.present
        ? ocrConfidence.value
        : this.ocrConfidence,
    wasManuallyCorrected: wasManuallyCorrected ?? this.wasManuallyCorrected,
    correctedFields: correctedFields ?? this.correctedFields,
    odometerPhotoUrl: odometerPhotoUrl.present
        ? odometerPhotoUrl.value
        : this.odometerPhotoUrl,
    pumpMeterPhotoUrl: pumpMeterPhotoUrl.present
        ? pumpMeterPhotoUrl.value
        : this.pumpMeterPhotoUrl,
    odometerOcrRawText: odometerOcrRawText.present
        ? odometerOcrRawText.value
        : this.odometerOcrRawText,
    pumpMeterOcrRawText: pumpMeterOcrRawText.present
        ? pumpMeterOcrRawText.value
        : this.pumpMeterOcrRawText,
    pendingSync: pendingSync ?? this.pendingSync,
    updatedAt: updatedAt ?? this.updatedAt,
    authoritativeUpdatedAt: authoritativeUpdatedAt.present
        ? authoritativeUpdatedAt.value
        : this.authoritativeUpdatedAt,
    retryCount: retryCount ?? this.retryCount,
  );
  FillUpRow copyWithCompanion(FillUpsCompanion data) {
    return FillUpRow(
      id: data.id.present ? data.id.value : this.id,
      bikeId: data.bikeId.present ? data.bikeId.value : this.bikeId,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      litres: data.litres.present ? data.litres.value : this.litres,
      odometerKm: data.odometerKm.present
          ? data.odometerKm.value
          : this.odometerKm,
      isFullTank: data.isFullTank.present
          ? data.isFullTank.value
          : this.isFullTank,
      odometerWasReset: data.odometerWasReset.present
          ? data.odometerWasReset.value
          : this.odometerWasReset,
      costInr: data.costInr.present ? data.costInr.value : this.costInr,
      ocrConfidence: data.ocrConfidence.present
          ? data.ocrConfidence.value
          : this.ocrConfidence,
      wasManuallyCorrected: data.wasManuallyCorrected.present
          ? data.wasManuallyCorrected.value
          : this.wasManuallyCorrected,
      correctedFields: data.correctedFields.present
          ? data.correctedFields.value
          : this.correctedFields,
      odometerPhotoUrl: data.odometerPhotoUrl.present
          ? data.odometerPhotoUrl.value
          : this.odometerPhotoUrl,
      pumpMeterPhotoUrl: data.pumpMeterPhotoUrl.present
          ? data.pumpMeterPhotoUrl.value
          : this.pumpMeterPhotoUrl,
      odometerOcrRawText: data.odometerOcrRawText.present
          ? data.odometerOcrRawText.value
          : this.odometerOcrRawText,
      pumpMeterOcrRawText: data.pumpMeterOcrRawText.present
          ? data.pumpMeterOcrRawText.value
          : this.pumpMeterOcrRawText,
      pendingSync: data.pendingSync.present
          ? data.pendingSync.value
          : this.pendingSync,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      authoritativeUpdatedAt: data.authoritativeUpdatedAt.present
          ? data.authoritativeUpdatedAt.value
          : this.authoritativeUpdatedAt,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FillUpRow(')
          ..write('id: $id, ')
          ..write('bikeId: $bikeId, ')
          ..write('timestamp: $timestamp, ')
          ..write('litres: $litres, ')
          ..write('odometerKm: $odometerKm, ')
          ..write('isFullTank: $isFullTank, ')
          ..write('odometerWasReset: $odometerWasReset, ')
          ..write('costInr: $costInr, ')
          ..write('ocrConfidence: $ocrConfidence, ')
          ..write('wasManuallyCorrected: $wasManuallyCorrected, ')
          ..write('correctedFields: $correctedFields, ')
          ..write('odometerPhotoUrl: $odometerPhotoUrl, ')
          ..write('pumpMeterPhotoUrl: $pumpMeterPhotoUrl, ')
          ..write('odometerOcrRawText: $odometerOcrRawText, ')
          ..write('pumpMeterOcrRawText: $pumpMeterOcrRawText, ')
          ..write('pendingSync: $pendingSync, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('authoritativeUpdatedAt: $authoritativeUpdatedAt, ')
          ..write('retryCount: $retryCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    bikeId,
    timestamp,
    litres,
    odometerKm,
    isFullTank,
    odometerWasReset,
    costInr,
    ocrConfidence,
    wasManuallyCorrected,
    correctedFields,
    odometerPhotoUrl,
    pumpMeterPhotoUrl,
    odometerOcrRawText,
    pumpMeterOcrRawText,
    pendingSync,
    updatedAt,
    authoritativeUpdatedAt,
    retryCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FillUpRow &&
          other.id == this.id &&
          other.bikeId == this.bikeId &&
          other.timestamp == this.timestamp &&
          other.litres == this.litres &&
          other.odometerKm == this.odometerKm &&
          other.isFullTank == this.isFullTank &&
          other.odometerWasReset == this.odometerWasReset &&
          other.costInr == this.costInr &&
          other.ocrConfidence == this.ocrConfidence &&
          other.wasManuallyCorrected == this.wasManuallyCorrected &&
          other.correctedFields == this.correctedFields &&
          other.odometerPhotoUrl == this.odometerPhotoUrl &&
          other.pumpMeterPhotoUrl == this.pumpMeterPhotoUrl &&
          other.odometerOcrRawText == this.odometerOcrRawText &&
          other.pumpMeterOcrRawText == this.pumpMeterOcrRawText &&
          other.pendingSync == this.pendingSync &&
          other.updatedAt == this.updatedAt &&
          other.authoritativeUpdatedAt == this.authoritativeUpdatedAt &&
          other.retryCount == this.retryCount);
}

class FillUpsCompanion extends UpdateCompanion<FillUpRow> {
  final Value<String> id;
  final Value<String?> bikeId;
  final Value<DateTime> timestamp;
  final Value<double> litres;
  final Value<int> odometerKm;
  final Value<bool> isFullTank;
  final Value<bool> odometerWasReset;
  final Value<double?> costInr;
  final Value<double?> ocrConfidence;
  final Value<bool> wasManuallyCorrected;
  final Value<List<dynamic>> correctedFields;
  final Value<String?> odometerPhotoUrl;
  final Value<String?> pumpMeterPhotoUrl;
  final Value<String?> odometerOcrRawText;
  final Value<String?> pumpMeterOcrRawText;
  final Value<bool> pendingSync;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> authoritativeUpdatedAt;
  final Value<int> retryCount;
  final Value<int> rowid;
  const FillUpsCompanion({
    this.id = const Value.absent(),
    this.bikeId = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.litres = const Value.absent(),
    this.odometerKm = const Value.absent(),
    this.isFullTank = const Value.absent(),
    this.odometerWasReset = const Value.absent(),
    this.costInr = const Value.absent(),
    this.ocrConfidence = const Value.absent(),
    this.wasManuallyCorrected = const Value.absent(),
    this.correctedFields = const Value.absent(),
    this.odometerPhotoUrl = const Value.absent(),
    this.pumpMeterPhotoUrl = const Value.absent(),
    this.odometerOcrRawText = const Value.absent(),
    this.pumpMeterOcrRawText = const Value.absent(),
    this.pendingSync = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.authoritativeUpdatedAt = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FillUpsCompanion.insert({
    required String id,
    this.bikeId = const Value.absent(),
    required DateTime timestamp,
    required double litres,
    required int odometerKm,
    this.isFullTank = const Value.absent(),
    this.odometerWasReset = const Value.absent(),
    this.costInr = const Value.absent(),
    this.ocrConfidence = const Value.absent(),
    this.wasManuallyCorrected = const Value.absent(),
    this.correctedFields = const Value.absent(),
    this.odometerPhotoUrl = const Value.absent(),
    this.pumpMeterPhotoUrl = const Value.absent(),
    this.odometerOcrRawText = const Value.absent(),
    this.pumpMeterOcrRawText = const Value.absent(),
    this.pendingSync = const Value.absent(),
    required DateTime updatedAt,
    this.authoritativeUpdatedAt = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       timestamp = Value(timestamp),
       litres = Value(litres),
       odometerKm = Value(odometerKm),
       updatedAt = Value(updatedAt);
  static Insertable<FillUpRow> custom({
    Expression<String>? id,
    Expression<String>? bikeId,
    Expression<DateTime>? timestamp,
    Expression<double>? litres,
    Expression<int>? odometerKm,
    Expression<bool>? isFullTank,
    Expression<bool>? odometerWasReset,
    Expression<double>? costInr,
    Expression<double>? ocrConfidence,
    Expression<bool>? wasManuallyCorrected,
    Expression<String>? correctedFields,
    Expression<String>? odometerPhotoUrl,
    Expression<String>? pumpMeterPhotoUrl,
    Expression<String>? odometerOcrRawText,
    Expression<String>? pumpMeterOcrRawText,
    Expression<bool>? pendingSync,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? authoritativeUpdatedAt,
    Expression<int>? retryCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bikeId != null) 'bike_id': bikeId,
      if (timestamp != null) 'timestamp': timestamp,
      if (litres != null) 'litres': litres,
      if (odometerKm != null) 'odometer_km': odometerKm,
      if (isFullTank != null) 'is_full_tank': isFullTank,
      if (odometerWasReset != null) 'odometer_was_reset': odometerWasReset,
      if (costInr != null) 'cost_inr': costInr,
      if (ocrConfidence != null) 'ocr_confidence': ocrConfidence,
      if (wasManuallyCorrected != null)
        'was_manually_corrected': wasManuallyCorrected,
      if (correctedFields != null) 'corrected_fields': correctedFields,
      if (odometerPhotoUrl != null) 'odometer_photo_url': odometerPhotoUrl,
      if (pumpMeterPhotoUrl != null) 'pump_meter_photo_url': pumpMeterPhotoUrl,
      if (odometerOcrRawText != null)
        'odometer_ocr_raw_text': odometerOcrRawText,
      if (pumpMeterOcrRawText != null)
        'pump_meter_ocr_raw_text': pumpMeterOcrRawText,
      if (pendingSync != null) 'pending_sync': pendingSync,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (authoritativeUpdatedAt != null)
        'authoritative_updated_at': authoritativeUpdatedAt,
      if (retryCount != null) 'retry_count': retryCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FillUpsCompanion copyWith({
    Value<String>? id,
    Value<String?>? bikeId,
    Value<DateTime>? timestamp,
    Value<double>? litres,
    Value<int>? odometerKm,
    Value<bool>? isFullTank,
    Value<bool>? odometerWasReset,
    Value<double?>? costInr,
    Value<double?>? ocrConfidence,
    Value<bool>? wasManuallyCorrected,
    Value<List<dynamic>>? correctedFields,
    Value<String?>? odometerPhotoUrl,
    Value<String?>? pumpMeterPhotoUrl,
    Value<String?>? odometerOcrRawText,
    Value<String?>? pumpMeterOcrRawText,
    Value<bool>? pendingSync,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? authoritativeUpdatedAt,
    Value<int>? retryCount,
    Value<int>? rowid,
  }) {
    return FillUpsCompanion(
      id: id ?? this.id,
      bikeId: bikeId ?? this.bikeId,
      timestamp: timestamp ?? this.timestamp,
      litres: litres ?? this.litres,
      odometerKm: odometerKm ?? this.odometerKm,
      isFullTank: isFullTank ?? this.isFullTank,
      odometerWasReset: odometerWasReset ?? this.odometerWasReset,
      costInr: costInr ?? this.costInr,
      ocrConfidence: ocrConfidence ?? this.ocrConfidence,
      wasManuallyCorrected: wasManuallyCorrected ?? this.wasManuallyCorrected,
      correctedFields: correctedFields ?? this.correctedFields,
      odometerPhotoUrl: odometerPhotoUrl ?? this.odometerPhotoUrl,
      pumpMeterPhotoUrl: pumpMeterPhotoUrl ?? this.pumpMeterPhotoUrl,
      odometerOcrRawText: odometerOcrRawText ?? this.odometerOcrRawText,
      pumpMeterOcrRawText: pumpMeterOcrRawText ?? this.pumpMeterOcrRawText,
      pendingSync: pendingSync ?? this.pendingSync,
      updatedAt: updatedAt ?? this.updatedAt,
      authoritativeUpdatedAt:
          authoritativeUpdatedAt ?? this.authoritativeUpdatedAt,
      retryCount: retryCount ?? this.retryCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (bikeId.present) {
      map['bike_id'] = Variable<String>(bikeId.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<DateTime>(timestamp.value);
    }
    if (litres.present) {
      map['litres'] = Variable<double>(litres.value);
    }
    if (odometerKm.present) {
      map['odometer_km'] = Variable<int>(odometerKm.value);
    }
    if (isFullTank.present) {
      map['is_full_tank'] = Variable<bool>(isFullTank.value);
    }
    if (odometerWasReset.present) {
      map['odometer_was_reset'] = Variable<bool>(odometerWasReset.value);
    }
    if (costInr.present) {
      map['cost_inr'] = Variable<double>(costInr.value);
    }
    if (ocrConfidence.present) {
      map['ocr_confidence'] = Variable<double>(ocrConfidence.value);
    }
    if (wasManuallyCorrected.present) {
      map['was_manually_corrected'] = Variable<bool>(
        wasManuallyCorrected.value,
      );
    }
    if (correctedFields.present) {
      map['corrected_fields'] = Variable<String>(
        $FillUpsTable.$convertercorrectedFields.toSql(correctedFields.value),
      );
    }
    if (odometerPhotoUrl.present) {
      map['odometer_photo_url'] = Variable<String>(odometerPhotoUrl.value);
    }
    if (pumpMeterPhotoUrl.present) {
      map['pump_meter_photo_url'] = Variable<String>(pumpMeterPhotoUrl.value);
    }
    if (odometerOcrRawText.present) {
      map['odometer_ocr_raw_text'] = Variable<String>(odometerOcrRawText.value);
    }
    if (pumpMeterOcrRawText.present) {
      map['pump_meter_ocr_raw_text'] = Variable<String>(
        pumpMeterOcrRawText.value,
      );
    }
    if (pendingSync.present) {
      map['pending_sync'] = Variable<bool>(pendingSync.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (authoritativeUpdatedAt.present) {
      map['authoritative_updated_at'] = Variable<DateTime>(
        authoritativeUpdatedAt.value,
      );
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FillUpsCompanion(')
          ..write('id: $id, ')
          ..write('bikeId: $bikeId, ')
          ..write('timestamp: $timestamp, ')
          ..write('litres: $litres, ')
          ..write('odometerKm: $odometerKm, ')
          ..write('isFullTank: $isFullTank, ')
          ..write('odometerWasReset: $odometerWasReset, ')
          ..write('costInr: $costInr, ')
          ..write('ocrConfidence: $ocrConfidence, ')
          ..write('wasManuallyCorrected: $wasManuallyCorrected, ')
          ..write('correctedFields: $correctedFields, ')
          ..write('odometerPhotoUrl: $odometerPhotoUrl, ')
          ..write('pumpMeterPhotoUrl: $pumpMeterPhotoUrl, ')
          ..write('odometerOcrRawText: $odometerOcrRawText, ')
          ..write('pumpMeterOcrRawText: $pumpMeterOcrRawText, ')
          ..write('pendingSync: $pendingSync, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('authoritativeUpdatedAt: $authoritativeUpdatedAt, ')
          ..write('retryCount: $retryCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncQueueEntriesTable extends SyncQueueEntries
    with TableInfo<$SyncQueueEntriesTable, SyncQueueEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncQueueEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _ownerUidMeta = const VerificationMeta(
    'ownerUid',
  );
  @override
  late final GeneratedColumn<String> ownerUid = GeneratedColumn<String>(
    'owner_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _parentPathMeta = const VerificationMeta(
    'parentPath',
  );
  @override
  late final GeneratedColumn<String> parentPath = GeneratedColumn<String>(
    'parent_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  late final GeneratedColumnWithTypeConverter<SyncFailureCode?, String>
  failureCode =
      GeneratedColumn<String>(
        'failure_code',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<SyncFailureCode?>(
        $SyncQueueEntriesTable.$converterfailureCoden,
      );
  static const VerificationMeta _errorReasonMeta = const VerificationMeta(
    'errorReason',
  );
  @override
  late final GeneratedColumn<String> errorReason = GeneratedColumn<String>(
    'error_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastAttemptedAtMeta = const VerificationMeta(
    'lastAttemptedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastAttemptedAt =
      GeneratedColumn<DateTime>(
        'last_attempted_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerUid,
    entityType,
    entityId,
    parentPath,
    operation,
    syncStatus,
    retryCount,
    failureCode,
    errorReason,
    createdAt,
    lastAttemptedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_queue_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncQueueEntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('owner_uid')) {
      context.handle(
        _ownerUidMeta,
        ownerUid.isAcceptableOrUnknown(data['owner_uid']!, _ownerUidMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerUidMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('parent_path')) {
      context.handle(
        _parentPathMeta,
        parentPath.isAcceptableOrUnknown(data['parent_path']!, _parentPathMeta),
      );
    } else if (isInserting) {
      context.missing(_parentPathMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    } else if (isInserting) {
      context.missing(_syncStatusMeta);
    }
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
      );
    }
    if (data.containsKey('error_reason')) {
      context.handle(
        _errorReasonMeta,
        errorReason.isAcceptableOrUnknown(
          data['error_reason']!,
          _errorReasonMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('last_attempted_at')) {
      context.handle(
        _lastAttemptedAtMeta,
        lastAttemptedAt.isAcceptableOrUnknown(
          data['last_attempted_at']!,
          _lastAttemptedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncQueueEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncQueueEntryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      ownerUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_uid'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      parentPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_path'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
      failureCode: $SyncQueueEntriesTable.$converterfailureCoden.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}failure_code'],
        ),
      ),
      errorReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_reason'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      lastAttemptedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_attempted_at'],
      ),
    );
  }

  @override
  $SyncQueueEntriesTable createAlias(String alias) {
    return $SyncQueueEntriesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<SyncFailureCode, String, String>
  $converterfailureCode = const EnumNameConverter<SyncFailureCode>(
    SyncFailureCode.values,
  );
  static JsonTypeConverter2<SyncFailureCode?, String?, String?>
  $converterfailureCoden = JsonTypeConverter2.asNullable($converterfailureCode);
}

class SyncQueueEntryRow extends DataClass
    implements Insertable<SyncQueueEntryRow> {
  final int id;

  /// The authenticated rider's Firebase UID, captured at creation. Immutable:
  /// never replaced with the current Firebase auth UID during processing.
  final String ownerUid;

  /// The type of entity this entry refers to, e.g. 'fill_up'.
  final String entityType;

  /// The UUID v4 of the entity row (e.g. the FillUp.id). Used by the push
  /// worker to read the entity back for reconstruction.
  final String entityId;

  /// Firestore parent path for the document write,
  /// e.g. 'users/{uid}/bikes/{bikeId}'.
  final String parentPath;

  /// The Firestore operation: 'create', 'update', or 'delete'.
  final String operation;

  /// Current sync status: 'pending' (retrying) or 'failed' (terminal). T-203
  /// D6: the processor only ever selects 'pending'; 'failed' is terminal and
  /// never auto-retried.
  final String syncStatus;

  /// How many push attempts have been made.
  final int retryCount;

  /// The typed, terminal failure classification (T-203 D2). Null while the
  /// entry is pending/retrying; set only when a permanent rejection moves the
  /// row to 'failed'. Stored as the enum's name via textEnum so reordering the
  /// enum is safe. Deliberately distinct from [errorReason]: this is the typed
  /// state permanence is read from, never a parsed string.
  final SyncFailureCode? failureCode;

  /// Raw server/exception diagnostic text. Null while the entry is only
  /// pending and has never been attempted. Holds the underlying error for the
  /// log; the rider-facing message is derived from [failureCode], not this.
  final String? errorReason;

  /// When this queue entry was created (local time).
  final DateTime createdAt;

  /// When the last push attempt was made. Null until the first attempt.
  final DateTime? lastAttemptedAt;
  const SyncQueueEntryRow({
    required this.id,
    required this.ownerUid,
    required this.entityType,
    required this.entityId,
    required this.parentPath,
    required this.operation,
    required this.syncStatus,
    required this.retryCount,
    this.failureCode,
    this.errorReason,
    required this.createdAt,
    this.lastAttemptedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['owner_uid'] = Variable<String>(ownerUid);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['parent_path'] = Variable<String>(parentPath);
    map['operation'] = Variable<String>(operation);
    map['sync_status'] = Variable<String>(syncStatus);
    map['retry_count'] = Variable<int>(retryCount);
    if (!nullToAbsent || failureCode != null) {
      map['failure_code'] = Variable<String>(
        $SyncQueueEntriesTable.$converterfailureCoden.toSql(failureCode),
      );
    }
    if (!nullToAbsent || errorReason != null) {
      map['error_reason'] = Variable<String>(errorReason);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || lastAttemptedAt != null) {
      map['last_attempted_at'] = Variable<DateTime>(lastAttemptedAt);
    }
    return map;
  }

  SyncQueueEntriesCompanion toCompanion(bool nullToAbsent) {
    return SyncQueueEntriesCompanion(
      id: Value(id),
      ownerUid: Value(ownerUid),
      entityType: Value(entityType),
      entityId: Value(entityId),
      parentPath: Value(parentPath),
      operation: Value(operation),
      syncStatus: Value(syncStatus),
      retryCount: Value(retryCount),
      failureCode: failureCode == null && nullToAbsent
          ? const Value.absent()
          : Value(failureCode),
      errorReason: errorReason == null && nullToAbsent
          ? const Value.absent()
          : Value(errorReason),
      createdAt: Value(createdAt),
      lastAttemptedAt: lastAttemptedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastAttemptedAt),
    );
  }

  factory SyncQueueEntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncQueueEntryRow(
      id: serializer.fromJson<int>(json['id']),
      ownerUid: serializer.fromJson<String>(json['ownerUid']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      parentPath: serializer.fromJson<String>(json['parentPath']),
      operation: serializer.fromJson<String>(json['operation']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      retryCount: serializer.fromJson<int>(json['retryCount']),
      failureCode: $SyncQueueEntriesTable.$converterfailureCoden.fromJson(
        serializer.fromJson<String?>(json['failureCode']),
      ),
      errorReason: serializer.fromJson<String?>(json['errorReason']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      lastAttemptedAt: serializer.fromJson<DateTime?>(json['lastAttemptedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'ownerUid': serializer.toJson<String>(ownerUid),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'parentPath': serializer.toJson<String>(parentPath),
      'operation': serializer.toJson<String>(operation),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'retryCount': serializer.toJson<int>(retryCount),
      'failureCode': serializer.toJson<String?>(
        $SyncQueueEntriesTable.$converterfailureCoden.toJson(failureCode),
      ),
      'errorReason': serializer.toJson<String?>(errorReason),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'lastAttemptedAt': serializer.toJson<DateTime?>(lastAttemptedAt),
    };
  }

  SyncQueueEntryRow copyWith({
    int? id,
    String? ownerUid,
    String? entityType,
    String? entityId,
    String? parentPath,
    String? operation,
    String? syncStatus,
    int? retryCount,
    Value<SyncFailureCode?> failureCode = const Value.absent(),
    Value<String?> errorReason = const Value.absent(),
    DateTime? createdAt,
    Value<DateTime?> lastAttemptedAt = const Value.absent(),
  }) => SyncQueueEntryRow(
    id: id ?? this.id,
    ownerUid: ownerUid ?? this.ownerUid,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    parentPath: parentPath ?? this.parentPath,
    operation: operation ?? this.operation,
    syncStatus: syncStatus ?? this.syncStatus,
    retryCount: retryCount ?? this.retryCount,
    failureCode: failureCode.present ? failureCode.value : this.failureCode,
    errorReason: errorReason.present ? errorReason.value : this.errorReason,
    createdAt: createdAt ?? this.createdAt,
    lastAttemptedAt: lastAttemptedAt.present
        ? lastAttemptedAt.value
        : this.lastAttemptedAt,
  );
  SyncQueueEntryRow copyWithCompanion(SyncQueueEntriesCompanion data) {
    return SyncQueueEntryRow(
      id: data.id.present ? data.id.value : this.id,
      ownerUid: data.ownerUid.present ? data.ownerUid.value : this.ownerUid,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      parentPath: data.parentPath.present
          ? data.parentPath.value
          : this.parentPath,
      operation: data.operation.present ? data.operation.value : this.operation,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
      failureCode: data.failureCode.present
          ? data.failureCode.value
          : this.failureCode,
      errorReason: data.errorReason.present
          ? data.errorReason.value
          : this.errorReason,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      lastAttemptedAt: data.lastAttemptedAt.present
          ? data.lastAttemptedAt.value
          : this.lastAttemptedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueEntryRow(')
          ..write('id: $id, ')
          ..write('ownerUid: $ownerUid, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('parentPath: $parentPath, ')
          ..write('operation: $operation, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('retryCount: $retryCount, ')
          ..write('failureCode: $failureCode, ')
          ..write('errorReason: $errorReason, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastAttemptedAt: $lastAttemptedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    ownerUid,
    entityType,
    entityId,
    parentPath,
    operation,
    syncStatus,
    retryCount,
    failureCode,
    errorReason,
    createdAt,
    lastAttemptedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncQueueEntryRow &&
          other.id == this.id &&
          other.ownerUid == this.ownerUid &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.parentPath == this.parentPath &&
          other.operation == this.operation &&
          other.syncStatus == this.syncStatus &&
          other.retryCount == this.retryCount &&
          other.failureCode == this.failureCode &&
          other.errorReason == this.errorReason &&
          other.createdAt == this.createdAt &&
          other.lastAttemptedAt == this.lastAttemptedAt);
}

class SyncQueueEntriesCompanion extends UpdateCompanion<SyncQueueEntryRow> {
  final Value<int> id;
  final Value<String> ownerUid;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> parentPath;
  final Value<String> operation;
  final Value<String> syncStatus;
  final Value<int> retryCount;
  final Value<SyncFailureCode?> failureCode;
  final Value<String?> errorReason;
  final Value<DateTime> createdAt;
  final Value<DateTime?> lastAttemptedAt;
  const SyncQueueEntriesCompanion({
    this.id = const Value.absent(),
    this.ownerUid = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.parentPath = const Value.absent(),
    this.operation = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.failureCode = const Value.absent(),
    this.errorReason = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.lastAttemptedAt = const Value.absent(),
  });
  SyncQueueEntriesCompanion.insert({
    this.id = const Value.absent(),
    required String ownerUid,
    required String entityType,
    required String entityId,
    required String parentPath,
    required String operation,
    required String syncStatus,
    this.retryCount = const Value.absent(),
    this.failureCode = const Value.absent(),
    this.errorReason = const Value.absent(),
    required DateTime createdAt,
    this.lastAttemptedAt = const Value.absent(),
  }) : ownerUid = Value(ownerUid),
       entityType = Value(entityType),
       entityId = Value(entityId),
       parentPath = Value(parentPath),
       operation = Value(operation),
       syncStatus = Value(syncStatus),
       createdAt = Value(createdAt);
  static Insertable<SyncQueueEntryRow> custom({
    Expression<int>? id,
    Expression<String>? ownerUid,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? parentPath,
    Expression<String>? operation,
    Expression<String>? syncStatus,
    Expression<int>? retryCount,
    Expression<String>? failureCode,
    Expression<String>? errorReason,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? lastAttemptedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerUid != null) 'owner_uid': ownerUid,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (parentPath != null) 'parent_path': parentPath,
      if (operation != null) 'operation': operation,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (retryCount != null) 'retry_count': retryCount,
      if (failureCode != null) 'failure_code': failureCode,
      if (errorReason != null) 'error_reason': errorReason,
      if (createdAt != null) 'created_at': createdAt,
      if (lastAttemptedAt != null) 'last_attempted_at': lastAttemptedAt,
    });
  }

  SyncQueueEntriesCompanion copyWith({
    Value<int>? id,
    Value<String>? ownerUid,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String>? parentPath,
    Value<String>? operation,
    Value<String>? syncStatus,
    Value<int>? retryCount,
    Value<SyncFailureCode?>? failureCode,
    Value<String?>? errorReason,
    Value<DateTime>? createdAt,
    Value<DateTime?>? lastAttemptedAt,
  }) {
    return SyncQueueEntriesCompanion(
      id: id ?? this.id,
      ownerUid: ownerUid ?? this.ownerUid,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      parentPath: parentPath ?? this.parentPath,
      operation: operation ?? this.operation,
      syncStatus: syncStatus ?? this.syncStatus,
      retryCount: retryCount ?? this.retryCount,
      failureCode: failureCode ?? this.failureCode,
      errorReason: errorReason ?? this.errorReason,
      createdAt: createdAt ?? this.createdAt,
      lastAttemptedAt: lastAttemptedAt ?? this.lastAttemptedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (ownerUid.present) {
      map['owner_uid'] = Variable<String>(ownerUid.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (parentPath.present) {
      map['parent_path'] = Variable<String>(parentPath.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (failureCode.present) {
      map['failure_code'] = Variable<String>(
        $SyncQueueEntriesTable.$converterfailureCoden.toSql(failureCode.value),
      );
    }
    if (errorReason.present) {
      map['error_reason'] = Variable<String>(errorReason.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (lastAttemptedAt.present) {
      map['last_attempted_at'] = Variable<DateTime>(lastAttemptedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueEntriesCompanion(')
          ..write('id: $id, ')
          ..write('ownerUid: $ownerUid, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('parentPath: $parentPath, ')
          ..write('operation: $operation, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('retryCount: $retryCount, ')
          ..write('failureCode: $failureCode, ')
          ..write('errorReason: $errorReason, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastAttemptedAt: $lastAttemptedAt')
          ..write(')'))
        .toString();
  }
}

class $RiderMetricsTable extends RiderMetrics
    with TableInfo<$RiderMetricsTable, RiderMetricsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RiderMetricsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownerUidMeta = const VerificationMeta(
    'ownerUid',
  );
  @override
  late final GeneratedColumn<String> ownerUid = GeneratedColumn<String>(
    'owner_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fillUpsLoggedMeta = const VerificationMeta(
    'fillUpsLogged',
  );
  @override
  late final GeneratedColumn<int> fillUpsLogged = GeneratedColumn<int>(
    'fill_ups_logged',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _servicesLoggedMeta = const VerificationMeta(
    'servicesLogged',
  );
  @override
  late final GeneratedColumn<int> servicesLogged = GeneratedColumn<int>(
    'services_logged',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _ridesLoggedMeta = const VerificationMeta(
    'ridesLogged',
  );
  @override
  late final GeneratedColumn<int> ridesLogged = GeneratedColumn<int>(
    'rides_logged',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    ownerUid,
    fillUpsLogged,
    servicesLogged,
    ridesLogged,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rider_metrics';
  @override
  VerificationContext validateIntegrity(
    Insertable<RiderMetricsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owner_uid')) {
      context.handle(
        _ownerUidMeta,
        ownerUid.isAcceptableOrUnknown(data['owner_uid']!, _ownerUidMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerUidMeta);
    }
    if (data.containsKey('fill_ups_logged')) {
      context.handle(
        _fillUpsLoggedMeta,
        fillUpsLogged.isAcceptableOrUnknown(
          data['fill_ups_logged']!,
          _fillUpsLoggedMeta,
        ),
      );
    }
    if (data.containsKey('services_logged')) {
      context.handle(
        _servicesLoggedMeta,
        servicesLogged.isAcceptableOrUnknown(
          data['services_logged']!,
          _servicesLoggedMeta,
        ),
      );
    }
    if (data.containsKey('rides_logged')) {
      context.handle(
        _ridesLoggedMeta,
        ridesLogged.isAcceptableOrUnknown(
          data['rides_logged']!,
          _ridesLoggedMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ownerUid};
  @override
  RiderMetricsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RiderMetricsRow(
      ownerUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_uid'],
      )!,
      fillUpsLogged: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fill_ups_logged'],
      )!,
      servicesLogged: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}services_logged'],
      )!,
      ridesLogged: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rides_logged'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $RiderMetricsTable createAlias(String alias) {
    return $RiderMetricsTable(attachedDatabase, alias);
  }
}

class RiderMetricsRow extends DataClass implements Insertable<RiderMetricsRow> {
  final String ownerUid;
  final int fillUpsLogged;

  /// Service records created (T-305). Incremented once per local commit
  /// inside the write transaction, exactly like fillUpsLogged (T-207):
  /// never on push, never reset by sync.
  final int servicesLogged;

  /// Rides finalized (T-401, T-207 mechanism). Incremented once per local
  /// finalization inside the write transaction, exactly like
  /// servicesLogged: never on push, never reset by sync. The increment
  /// itself lands with the recorder/finalizer slice; this column is the
  /// schema foundation for it.
  final int ridesLogged;
  final DateTime updatedAt;
  const RiderMetricsRow({
    required this.ownerUid,
    required this.fillUpsLogged,
    required this.servicesLogged,
    required this.ridesLogged,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owner_uid'] = Variable<String>(ownerUid);
    map['fill_ups_logged'] = Variable<int>(fillUpsLogged);
    map['services_logged'] = Variable<int>(servicesLogged);
    map['rides_logged'] = Variable<int>(ridesLogged);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  RiderMetricsCompanion toCompanion(bool nullToAbsent) {
    return RiderMetricsCompanion(
      ownerUid: Value(ownerUid),
      fillUpsLogged: Value(fillUpsLogged),
      servicesLogged: Value(servicesLogged),
      ridesLogged: Value(ridesLogged),
      updatedAt: Value(updatedAt),
    );
  }

  factory RiderMetricsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RiderMetricsRow(
      ownerUid: serializer.fromJson<String>(json['ownerUid']),
      fillUpsLogged: serializer.fromJson<int>(json['fillUpsLogged']),
      servicesLogged: serializer.fromJson<int>(json['servicesLogged']),
      ridesLogged: serializer.fromJson<int>(json['ridesLogged']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownerUid': serializer.toJson<String>(ownerUid),
      'fillUpsLogged': serializer.toJson<int>(fillUpsLogged),
      'servicesLogged': serializer.toJson<int>(servicesLogged),
      'ridesLogged': serializer.toJson<int>(ridesLogged),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  RiderMetricsRow copyWith({
    String? ownerUid,
    int? fillUpsLogged,
    int? servicesLogged,
    int? ridesLogged,
    DateTime? updatedAt,
  }) => RiderMetricsRow(
    ownerUid: ownerUid ?? this.ownerUid,
    fillUpsLogged: fillUpsLogged ?? this.fillUpsLogged,
    servicesLogged: servicesLogged ?? this.servicesLogged,
    ridesLogged: ridesLogged ?? this.ridesLogged,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  RiderMetricsRow copyWithCompanion(RiderMetricsCompanion data) {
    return RiderMetricsRow(
      ownerUid: data.ownerUid.present ? data.ownerUid.value : this.ownerUid,
      fillUpsLogged: data.fillUpsLogged.present
          ? data.fillUpsLogged.value
          : this.fillUpsLogged,
      servicesLogged: data.servicesLogged.present
          ? data.servicesLogged.value
          : this.servicesLogged,
      ridesLogged: data.ridesLogged.present
          ? data.ridesLogged.value
          : this.ridesLogged,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RiderMetricsRow(')
          ..write('ownerUid: $ownerUid, ')
          ..write('fillUpsLogged: $fillUpsLogged, ')
          ..write('servicesLogged: $servicesLogged, ')
          ..write('ridesLogged: $ridesLogged, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ownerUid,
    fillUpsLogged,
    servicesLogged,
    ridesLogged,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RiderMetricsRow &&
          other.ownerUid == this.ownerUid &&
          other.fillUpsLogged == this.fillUpsLogged &&
          other.servicesLogged == this.servicesLogged &&
          other.ridesLogged == this.ridesLogged &&
          other.updatedAt == this.updatedAt);
}

class RiderMetricsCompanion extends UpdateCompanion<RiderMetricsRow> {
  final Value<String> ownerUid;
  final Value<int> fillUpsLogged;
  final Value<int> servicesLogged;
  final Value<int> ridesLogged;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const RiderMetricsCompanion({
    this.ownerUid = const Value.absent(),
    this.fillUpsLogged = const Value.absent(),
    this.servicesLogged = const Value.absent(),
    this.ridesLogged = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RiderMetricsCompanion.insert({
    required String ownerUid,
    this.fillUpsLogged = const Value.absent(),
    this.servicesLogged = const Value.absent(),
    this.ridesLogged = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : ownerUid = Value(ownerUid),
       updatedAt = Value(updatedAt);
  static Insertable<RiderMetricsRow> custom({
    Expression<String>? ownerUid,
    Expression<int>? fillUpsLogged,
    Expression<int>? servicesLogged,
    Expression<int>? ridesLogged,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownerUid != null) 'owner_uid': ownerUid,
      if (fillUpsLogged != null) 'fill_ups_logged': fillUpsLogged,
      if (servicesLogged != null) 'services_logged': servicesLogged,
      if (ridesLogged != null) 'rides_logged': ridesLogged,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RiderMetricsCompanion copyWith({
    Value<String>? ownerUid,
    Value<int>? fillUpsLogged,
    Value<int>? servicesLogged,
    Value<int>? ridesLogged,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return RiderMetricsCompanion(
      ownerUid: ownerUid ?? this.ownerUid,
      fillUpsLogged: fillUpsLogged ?? this.fillUpsLogged,
      servicesLogged: servicesLogged ?? this.servicesLogged,
      ridesLogged: ridesLogged ?? this.ridesLogged,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownerUid.present) {
      map['owner_uid'] = Variable<String>(ownerUid.value);
    }
    if (fillUpsLogged.present) {
      map['fill_ups_logged'] = Variable<int>(fillUpsLogged.value);
    }
    if (servicesLogged.present) {
      map['services_logged'] = Variable<int>(servicesLogged.value);
    }
    if (ridesLogged.present) {
      map['rides_logged'] = Variable<int>(ridesLogged.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RiderMetricsCompanion(')
          ..write('ownerUid: $ownerUid, ')
          ..write('fillUpsLogged: $fillUpsLogged, ')
          ..write('servicesLogged: $servicesLogged, ')
          ..write('ridesLogged: $ridesLogged, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncWatermarksTable extends SyncWatermarks
    with TableInfo<$SyncWatermarksTable, SyncWatermark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncWatermarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerUidMeta = const VerificationMeta(
    'ownerUid',
  );
  @override
  late final GeneratedColumn<String> ownerUid = GeneratedColumn<String>(
    'owner_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bikeIdMeta = const VerificationMeta('bikeId');
  @override
  late final GeneratedColumn<String> bikeId = GeneratedColumn<String>(
    'bike_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastTsMillisMeta = const VerificationMeta(
    'lastTsMillis',
  );
  @override
  late final GeneratedColumn<int> lastTsMillis = GeneratedColumn<int>(
    'last_ts_millis',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastDocIdMeta = const VerificationMeta(
    'lastDocId',
  );
  @override
  late final GeneratedColumn<String> lastDocId = GeneratedColumn<String>(
    'last_doc_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _legacyDoneMeta = const VerificationMeta(
    'legacyDone',
  );
  @override
  late final GeneratedColumn<bool> legacyDone = GeneratedColumn<bool>(
    'legacy_done',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("legacy_done" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    scope,
    ownerUid,
    bikeId,
    lastTsMillis,
    lastDocId,
    legacyDone,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_watermarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncWatermark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeMeta);
    }
    if (data.containsKey('owner_uid')) {
      context.handle(
        _ownerUidMeta,
        ownerUid.isAcceptableOrUnknown(data['owner_uid']!, _ownerUidMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerUidMeta);
    }
    if (data.containsKey('bike_id')) {
      context.handle(
        _bikeIdMeta,
        bikeId.isAcceptableOrUnknown(data['bike_id']!, _bikeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bikeIdMeta);
    }
    if (data.containsKey('last_ts_millis')) {
      context.handle(
        _lastTsMillisMeta,
        lastTsMillis.isAcceptableOrUnknown(
          data['last_ts_millis']!,
          _lastTsMillisMeta,
        ),
      );
    }
    if (data.containsKey('last_doc_id')) {
      context.handle(
        _lastDocIdMeta,
        lastDocId.isAcceptableOrUnknown(data['last_doc_id']!, _lastDocIdMeta),
      );
    }
    if (data.containsKey('legacy_done')) {
      context.handle(
        _legacyDoneMeta,
        legacyDone.isAcceptableOrUnknown(data['legacy_done']!, _legacyDoneMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scope};
  @override
  SyncWatermark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncWatermark(
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      )!,
      ownerUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_uid'],
      )!,
      bikeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bike_id'],
      )!,
      lastTsMillis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_ts_millis'],
      ),
      lastDocId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_doc_id'],
      ),
      legacyDone: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}legacy_done'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SyncWatermarksTable createAlias(String alias) {
    return $SyncWatermarksTable(attachedDatabase, alias);
  }
}

class SyncWatermark extends DataClass implements Insertable<SyncWatermark> {
  /// Deterministic scope identity, e.g. `fillUps/uid-1/bike-1`. Primary key.
  final String scope;

  /// Redundant owner/bike columns for readable queries; the scope string
  /// remains the identity.
  final String ownerUid;
  final String bikeId;

  /// Last committed stamped cursor, epoch millis. Null while the stamped
  /// phase has never committed (fresh scope, or legacy-only history).
  final int? lastTsMillis;

  /// Document id of the last committed row (tie-breaker; timestamps alone
  /// are not unique, and Drift persists seconds only). Null with a null
  /// [lastTsMillis].
  final String? lastDocId;

  /// Whether the legacy (null-timestamp) sweep has been fully drained at
  /// least once. After that, each run performs only a bounded head-check
  /// for skew-window stragglers instead of a full rescan.
  final bool legacyDone;

  /// Local bookkeeping: last time this row was written.
  final DateTime updatedAt;
  const SyncWatermark({
    required this.scope,
    required this.ownerUid,
    required this.bikeId,
    this.lastTsMillis,
    this.lastDocId,
    required this.legacyDone,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['scope'] = Variable<String>(scope);
    map['owner_uid'] = Variable<String>(ownerUid);
    map['bike_id'] = Variable<String>(bikeId);
    if (!nullToAbsent || lastTsMillis != null) {
      map['last_ts_millis'] = Variable<int>(lastTsMillis);
    }
    if (!nullToAbsent || lastDocId != null) {
      map['last_doc_id'] = Variable<String>(lastDocId);
    }
    map['legacy_done'] = Variable<bool>(legacyDone);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  SyncWatermarksCompanion toCompanion(bool nullToAbsent) {
    return SyncWatermarksCompanion(
      scope: Value(scope),
      ownerUid: Value(ownerUid),
      bikeId: Value(bikeId),
      lastTsMillis: lastTsMillis == null && nullToAbsent
          ? const Value.absent()
          : Value(lastTsMillis),
      lastDocId: lastDocId == null && nullToAbsent
          ? const Value.absent()
          : Value(lastDocId),
      legacyDone: Value(legacyDone),
      updatedAt: Value(updatedAt),
    );
  }

  factory SyncWatermark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncWatermark(
      scope: serializer.fromJson<String>(json['scope']),
      ownerUid: serializer.fromJson<String>(json['ownerUid']),
      bikeId: serializer.fromJson<String>(json['bikeId']),
      lastTsMillis: serializer.fromJson<int?>(json['lastTsMillis']),
      lastDocId: serializer.fromJson<String?>(json['lastDocId']),
      legacyDone: serializer.fromJson<bool>(json['legacyDone']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scope': serializer.toJson<String>(scope),
      'ownerUid': serializer.toJson<String>(ownerUid),
      'bikeId': serializer.toJson<String>(bikeId),
      'lastTsMillis': serializer.toJson<int?>(lastTsMillis),
      'lastDocId': serializer.toJson<String?>(lastDocId),
      'legacyDone': serializer.toJson<bool>(legacyDone),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  SyncWatermark copyWith({
    String? scope,
    String? ownerUid,
    String? bikeId,
    Value<int?> lastTsMillis = const Value.absent(),
    Value<String?> lastDocId = const Value.absent(),
    bool? legacyDone,
    DateTime? updatedAt,
  }) => SyncWatermark(
    scope: scope ?? this.scope,
    ownerUid: ownerUid ?? this.ownerUid,
    bikeId: bikeId ?? this.bikeId,
    lastTsMillis: lastTsMillis.present ? lastTsMillis.value : this.lastTsMillis,
    lastDocId: lastDocId.present ? lastDocId.value : this.lastDocId,
    legacyDone: legacyDone ?? this.legacyDone,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SyncWatermark copyWithCompanion(SyncWatermarksCompanion data) {
    return SyncWatermark(
      scope: data.scope.present ? data.scope.value : this.scope,
      ownerUid: data.ownerUid.present ? data.ownerUid.value : this.ownerUid,
      bikeId: data.bikeId.present ? data.bikeId.value : this.bikeId,
      lastTsMillis: data.lastTsMillis.present
          ? data.lastTsMillis.value
          : this.lastTsMillis,
      lastDocId: data.lastDocId.present ? data.lastDocId.value : this.lastDocId,
      legacyDone: data.legacyDone.present
          ? data.legacyDone.value
          : this.legacyDone,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncWatermark(')
          ..write('scope: $scope, ')
          ..write('ownerUid: $ownerUid, ')
          ..write('bikeId: $bikeId, ')
          ..write('lastTsMillis: $lastTsMillis, ')
          ..write('lastDocId: $lastDocId, ')
          ..write('legacyDone: $legacyDone, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    scope,
    ownerUid,
    bikeId,
    lastTsMillis,
    lastDocId,
    legacyDone,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncWatermark &&
          other.scope == this.scope &&
          other.ownerUid == this.ownerUid &&
          other.bikeId == this.bikeId &&
          other.lastTsMillis == this.lastTsMillis &&
          other.lastDocId == this.lastDocId &&
          other.legacyDone == this.legacyDone &&
          other.updatedAt == this.updatedAt);
}

class SyncWatermarksCompanion extends UpdateCompanion<SyncWatermark> {
  final Value<String> scope;
  final Value<String> ownerUid;
  final Value<String> bikeId;
  final Value<int?> lastTsMillis;
  final Value<String?> lastDocId;
  final Value<bool> legacyDone;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const SyncWatermarksCompanion({
    this.scope = const Value.absent(),
    this.ownerUid = const Value.absent(),
    this.bikeId = const Value.absent(),
    this.lastTsMillis = const Value.absent(),
    this.lastDocId = const Value.absent(),
    this.legacyDone = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncWatermarksCompanion.insert({
    required String scope,
    required String ownerUid,
    required String bikeId,
    this.lastTsMillis = const Value.absent(),
    this.lastDocId = const Value.absent(),
    this.legacyDone = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : scope = Value(scope),
       ownerUid = Value(ownerUid),
       bikeId = Value(bikeId),
       updatedAt = Value(updatedAt);
  static Insertable<SyncWatermark> custom({
    Expression<String>? scope,
    Expression<String>? ownerUid,
    Expression<String>? bikeId,
    Expression<int>? lastTsMillis,
    Expression<String>? lastDocId,
    Expression<bool>? legacyDone,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scope != null) 'scope': scope,
      if (ownerUid != null) 'owner_uid': ownerUid,
      if (bikeId != null) 'bike_id': bikeId,
      if (lastTsMillis != null) 'last_ts_millis': lastTsMillis,
      if (lastDocId != null) 'last_doc_id': lastDocId,
      if (legacyDone != null) 'legacy_done': legacyDone,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncWatermarksCompanion copyWith({
    Value<String>? scope,
    Value<String>? ownerUid,
    Value<String>? bikeId,
    Value<int?>? lastTsMillis,
    Value<String?>? lastDocId,
    Value<bool>? legacyDone,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return SyncWatermarksCompanion(
      scope: scope ?? this.scope,
      ownerUid: ownerUid ?? this.ownerUid,
      bikeId: bikeId ?? this.bikeId,
      lastTsMillis: lastTsMillis ?? this.lastTsMillis,
      lastDocId: lastDocId ?? this.lastDocId,
      legacyDone: legacyDone ?? this.legacyDone,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (ownerUid.present) {
      map['owner_uid'] = Variable<String>(ownerUid.value);
    }
    if (bikeId.present) {
      map['bike_id'] = Variable<String>(bikeId.value);
    }
    if (lastTsMillis.present) {
      map['last_ts_millis'] = Variable<int>(lastTsMillis.value);
    }
    if (lastDocId.present) {
      map['last_doc_id'] = Variable<String>(lastDocId.value);
    }
    if (legacyDone.present) {
      map['legacy_done'] = Variable<bool>(legacyDone.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncWatermarksCompanion(')
          ..write('scope: $scope, ')
          ..write('ownerUid: $ownerUid, ')
          ..write('bikeId: $bikeId, ')
          ..write('lastTsMillis: $lastTsMillis, ')
          ..write('lastDocId: $lastDocId, ')
          ..write('legacyDone: $legacyDone, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncConflictsTable extends SyncConflicts
    with TableInfo<$SyncConflictsTable, SyncConflict> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncConflictsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _loserPayloadMeta = const VerificationMeta(
    'loserPayload',
  );
  @override
  late final GeneratedColumn<String> loserPayload = GeneratedColumn<String>(
    'loser_payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _loserUpdatedAtMeta = const VerificationMeta(
    'loserUpdatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> loserUpdatedAt =
      GeneratedColumn<DateTime>(
        'loser_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _winnerUpdatedAtMeta = const VerificationMeta(
    'winnerUpdatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> winnerUpdatedAt =
      GeneratedColumn<DateTime>(
        'winner_updated_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _capturedAtMeta = const VerificationMeta(
    'capturedAt',
  );
  @override
  late final GeneratedColumn<DateTime> capturedAt = GeneratedColumn<DateTime>(
    'captured_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resolvedMeta = const VerificationMeta(
    'resolved',
  );
  @override
  late final GeneratedColumn<bool> resolved = GeneratedColumn<bool>(
    'resolved',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("resolved" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _resolvedAtMeta = const VerificationMeta(
    'resolvedAt',
  );
  @override
  late final GeneratedColumn<DateTime> resolvedAt = GeneratedColumn<DateTime>(
    'resolved_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    entityType,
    entityId,
    loserPayload,
    loserUpdatedAt,
    winnerUpdatedAt,
    capturedAt,
    reason,
    resolved,
    resolvedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_conflicts';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncConflict> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('loser_payload')) {
      context.handle(
        _loserPayloadMeta,
        loserPayload.isAcceptableOrUnknown(
          data['loser_payload']!,
          _loserPayloadMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_loserPayloadMeta);
    }
    if (data.containsKey('loser_updated_at')) {
      context.handle(
        _loserUpdatedAtMeta,
        loserUpdatedAt.isAcceptableOrUnknown(
          data['loser_updated_at']!,
          _loserUpdatedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_loserUpdatedAtMeta);
    }
    if (data.containsKey('winner_updated_at')) {
      context.handle(
        _winnerUpdatedAtMeta,
        winnerUpdatedAt.isAcceptableOrUnknown(
          data['winner_updated_at']!,
          _winnerUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('captured_at')) {
      context.handle(
        _capturedAtMeta,
        capturedAt.isAcceptableOrUnknown(data['captured_at']!, _capturedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_capturedAtMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('resolved')) {
      context.handle(
        _resolvedMeta,
        resolved.isAcceptableOrUnknown(data['resolved']!, _resolvedMeta),
      );
    }
    if (data.containsKey('resolved_at')) {
      context.handle(
        _resolvedAtMeta,
        resolvedAt.isAcceptableOrUnknown(data['resolved_at']!, _resolvedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {entityType, entityId},
  ];
  @override
  SyncConflict map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncConflict(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      loserPayload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}loser_payload'],
      )!,
      loserUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}loser_updated_at'],
      )!,
      winnerUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}winner_updated_at'],
      ),
      capturedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}captured_at'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      resolved: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}resolved'],
      )!,
      resolvedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}resolved_at'],
      ),
    );
  }

  @override
  $SyncConflictsTable createAlias(String alias) {
    return $SyncConflictsTable(attachedDatabase, alias);
  }
}

class SyncConflict extends DataClass implements Insertable<SyncConflict> {
  final int id;
  final String entityType;
  final String entityId;

  /// JSON map of the complete losing local entity (see FillUp.toMap).
  final String loserPayload;

  /// The loser's device-clock updatedAt at capture time.
  final DateTime loserUpdatedAt;

  /// The winner's authoritative updatedAt; null when the winner is a
  /// legacy (epoch) version.
  final DateTime? winnerUpdatedAt;

  /// Local capture time.
  final DateTime capturedAt;

  /// Why the loser lost. Currently always `remote-newer`; a fixed string,
  /// never a parsed message.
  final String reason;

  /// Recovery state. False until the rider resolves it elsewhere.
  final bool resolved;
  final DateTime? resolvedAt;
  const SyncConflict({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.loserPayload,
    required this.loserUpdatedAt,
    this.winnerUpdatedAt,
    required this.capturedAt,
    required this.reason,
    required this.resolved,
    this.resolvedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['loser_payload'] = Variable<String>(loserPayload);
    map['loser_updated_at'] = Variable<DateTime>(loserUpdatedAt);
    if (!nullToAbsent || winnerUpdatedAt != null) {
      map['winner_updated_at'] = Variable<DateTime>(winnerUpdatedAt);
    }
    map['captured_at'] = Variable<DateTime>(capturedAt);
    map['reason'] = Variable<String>(reason);
    map['resolved'] = Variable<bool>(resolved);
    if (!nullToAbsent || resolvedAt != null) {
      map['resolved_at'] = Variable<DateTime>(resolvedAt);
    }
    return map;
  }

  SyncConflictsCompanion toCompanion(bool nullToAbsent) {
    return SyncConflictsCompanion(
      id: Value(id),
      entityType: Value(entityType),
      entityId: Value(entityId),
      loserPayload: Value(loserPayload),
      loserUpdatedAt: Value(loserUpdatedAt),
      winnerUpdatedAt: winnerUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(winnerUpdatedAt),
      capturedAt: Value(capturedAt),
      reason: Value(reason),
      resolved: Value(resolved),
      resolvedAt: resolvedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedAt),
    );
  }

  factory SyncConflict.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncConflict(
      id: serializer.fromJson<int>(json['id']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      loserPayload: serializer.fromJson<String>(json['loserPayload']),
      loserUpdatedAt: serializer.fromJson<DateTime>(json['loserUpdatedAt']),
      winnerUpdatedAt: serializer.fromJson<DateTime?>(json['winnerUpdatedAt']),
      capturedAt: serializer.fromJson<DateTime>(json['capturedAt']),
      reason: serializer.fromJson<String>(json['reason']),
      resolved: serializer.fromJson<bool>(json['resolved']),
      resolvedAt: serializer.fromJson<DateTime?>(json['resolvedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'loserPayload': serializer.toJson<String>(loserPayload),
      'loserUpdatedAt': serializer.toJson<DateTime>(loserUpdatedAt),
      'winnerUpdatedAt': serializer.toJson<DateTime?>(winnerUpdatedAt),
      'capturedAt': serializer.toJson<DateTime>(capturedAt),
      'reason': serializer.toJson<String>(reason),
      'resolved': serializer.toJson<bool>(resolved),
      'resolvedAt': serializer.toJson<DateTime?>(resolvedAt),
    };
  }

  SyncConflict copyWith({
    int? id,
    String? entityType,
    String? entityId,
    String? loserPayload,
    DateTime? loserUpdatedAt,
    Value<DateTime?> winnerUpdatedAt = const Value.absent(),
    DateTime? capturedAt,
    String? reason,
    bool? resolved,
    Value<DateTime?> resolvedAt = const Value.absent(),
  }) => SyncConflict(
    id: id ?? this.id,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    loserPayload: loserPayload ?? this.loserPayload,
    loserUpdatedAt: loserUpdatedAt ?? this.loserUpdatedAt,
    winnerUpdatedAt: winnerUpdatedAt.present
        ? winnerUpdatedAt.value
        : this.winnerUpdatedAt,
    capturedAt: capturedAt ?? this.capturedAt,
    reason: reason ?? this.reason,
    resolved: resolved ?? this.resolved,
    resolvedAt: resolvedAt.present ? resolvedAt.value : this.resolvedAt,
  );
  SyncConflict copyWithCompanion(SyncConflictsCompanion data) {
    return SyncConflict(
      id: data.id.present ? data.id.value : this.id,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      loserPayload: data.loserPayload.present
          ? data.loserPayload.value
          : this.loserPayload,
      loserUpdatedAt: data.loserUpdatedAt.present
          ? data.loserUpdatedAt.value
          : this.loserUpdatedAt,
      winnerUpdatedAt: data.winnerUpdatedAt.present
          ? data.winnerUpdatedAt.value
          : this.winnerUpdatedAt,
      capturedAt: data.capturedAt.present
          ? data.capturedAt.value
          : this.capturedAt,
      reason: data.reason.present ? data.reason.value : this.reason,
      resolved: data.resolved.present ? data.resolved.value : this.resolved,
      resolvedAt: data.resolvedAt.present
          ? data.resolvedAt.value
          : this.resolvedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncConflict(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('loserPayload: $loserPayload, ')
          ..write('loserUpdatedAt: $loserUpdatedAt, ')
          ..write('winnerUpdatedAt: $winnerUpdatedAt, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('reason: $reason, ')
          ..write('resolved: $resolved, ')
          ..write('resolvedAt: $resolvedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    entityType,
    entityId,
    loserPayload,
    loserUpdatedAt,
    winnerUpdatedAt,
    capturedAt,
    reason,
    resolved,
    resolvedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncConflict &&
          other.id == this.id &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.loserPayload == this.loserPayload &&
          other.loserUpdatedAt == this.loserUpdatedAt &&
          other.winnerUpdatedAt == this.winnerUpdatedAt &&
          other.capturedAt == this.capturedAt &&
          other.reason == this.reason &&
          other.resolved == this.resolved &&
          other.resolvedAt == this.resolvedAt);
}

class SyncConflictsCompanion extends UpdateCompanion<SyncConflict> {
  final Value<int> id;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> loserPayload;
  final Value<DateTime> loserUpdatedAt;
  final Value<DateTime?> winnerUpdatedAt;
  final Value<DateTime> capturedAt;
  final Value<String> reason;
  final Value<bool> resolved;
  final Value<DateTime?> resolvedAt;
  const SyncConflictsCompanion({
    this.id = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.loserPayload = const Value.absent(),
    this.loserUpdatedAt = const Value.absent(),
    this.winnerUpdatedAt = const Value.absent(),
    this.capturedAt = const Value.absent(),
    this.reason = const Value.absent(),
    this.resolved = const Value.absent(),
    this.resolvedAt = const Value.absent(),
  });
  SyncConflictsCompanion.insert({
    this.id = const Value.absent(),
    required String entityType,
    required String entityId,
    required String loserPayload,
    required DateTime loserUpdatedAt,
    this.winnerUpdatedAt = const Value.absent(),
    required DateTime capturedAt,
    required String reason,
    this.resolved = const Value.absent(),
    this.resolvedAt = const Value.absent(),
  }) : entityType = Value(entityType),
       entityId = Value(entityId),
       loserPayload = Value(loserPayload),
       loserUpdatedAt = Value(loserUpdatedAt),
       capturedAt = Value(capturedAt),
       reason = Value(reason);
  static Insertable<SyncConflict> custom({
    Expression<int>? id,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? loserPayload,
    Expression<DateTime>? loserUpdatedAt,
    Expression<DateTime>? winnerUpdatedAt,
    Expression<DateTime>? capturedAt,
    Expression<String>? reason,
    Expression<bool>? resolved,
    Expression<DateTime>? resolvedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (loserPayload != null) 'loser_payload': loserPayload,
      if (loserUpdatedAt != null) 'loser_updated_at': loserUpdatedAt,
      if (winnerUpdatedAt != null) 'winner_updated_at': winnerUpdatedAt,
      if (capturedAt != null) 'captured_at': capturedAt,
      if (reason != null) 'reason': reason,
      if (resolved != null) 'resolved': resolved,
      if (resolvedAt != null) 'resolved_at': resolvedAt,
    });
  }

  SyncConflictsCompanion copyWith({
    Value<int>? id,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String>? loserPayload,
    Value<DateTime>? loserUpdatedAt,
    Value<DateTime?>? winnerUpdatedAt,
    Value<DateTime>? capturedAt,
    Value<String>? reason,
    Value<bool>? resolved,
    Value<DateTime?>? resolvedAt,
  }) {
    return SyncConflictsCompanion(
      id: id ?? this.id,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      loserPayload: loserPayload ?? this.loserPayload,
      loserUpdatedAt: loserUpdatedAt ?? this.loserUpdatedAt,
      winnerUpdatedAt: winnerUpdatedAt ?? this.winnerUpdatedAt,
      capturedAt: capturedAt ?? this.capturedAt,
      reason: reason ?? this.reason,
      resolved: resolved ?? this.resolved,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (loserPayload.present) {
      map['loser_payload'] = Variable<String>(loserPayload.value);
    }
    if (loserUpdatedAt.present) {
      map['loser_updated_at'] = Variable<DateTime>(loserUpdatedAt.value);
    }
    if (winnerUpdatedAt.present) {
      map['winner_updated_at'] = Variable<DateTime>(winnerUpdatedAt.value);
    }
    if (capturedAt.present) {
      map['captured_at'] = Variable<DateTime>(capturedAt.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (resolved.present) {
      map['resolved'] = Variable<bool>(resolved.value);
    }
    if (resolvedAt.present) {
      map['resolved_at'] = Variable<DateTime>(resolvedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncConflictsCompanion(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('loserPayload: $loserPayload, ')
          ..write('loserUpdatedAt: $loserUpdatedAt, ')
          ..write('winnerUpdatedAt: $winnerUpdatedAt, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('reason: $reason, ')
          ..write('resolved: $resolved, ')
          ..write('resolvedAt: $resolvedAt')
          ..write(')'))
        .toString();
  }
}

class $ServiceRecordsTable extends ServiceRecords
    with TableInfo<$ServiceRecordsTable, ServiceRecordRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ServiceRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bikeIdMeta = const VerificationMeta('bikeId');
  @override
  late final GeneratedColumn<String> bikeId = GeneratedColumn<String>(
    'bike_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serviceTypeMeta = const VerificationMeta(
    'serviceType',
  );
  @override
  late final GeneratedColumn<String> serviceType = GeneratedColumn<String>(
    'service_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _odometerKmMeta = const VerificationMeta(
    'odometerKm',
  );
  @override
  late final GeneratedColumn<int> odometerKm = GeneratedColumn<int>(
    'odometer_km',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serviceDateMeta = const VerificationMeta(
    'serviceDate',
  );
  @override
  late final GeneratedColumn<DateTime> serviceDate = GeneratedColumn<DateTime>(
    'service_date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _costInrMeta = const VerificationMeta(
    'costInr',
  );
  @override
  late final GeneratedColumn<double> costInr = GeneratedColumn<double>(
    'cost_inr',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serviceNumberMeta = const VerificationMeta(
    'serviceNumber',
  );
  @override
  late final GeneratedColumn<int> serviceNumber = GeneratedColumn<int>(
    'service_number',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<dynamic>, String>
  maintenanceItems =
      GeneratedColumn<String>(
        'maintenance_items',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      ).withConverter<List<dynamic>>(
        $ServiceRecordsTable.$convertermaintenanceItems,
      );
  static const VerificationMeta _workshopMeta = const VerificationMeta(
    'workshop',
  );
  @override
  late final GeneratedColumn<String> workshop = GeneratedColumn<String>(
    'workshop',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isScheduledRepairMeta = const VerificationMeta(
    'isScheduledRepair',
  );
  @override
  late final GeneratedColumn<bool> isScheduledRepair = GeneratedColumn<bool>(
    'is_scheduled_repair',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_scheduled_repair" IN (0, 1))',
    ),
  );
  static const VerificationMeta _pendingSyncMeta = const VerificationMeta(
    'pendingSync',
  );
  @override
  late final GeneratedColumn<bool> pendingSync = GeneratedColumn<bool>(
    'pending_sync',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pending_sync" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authoritativeUpdatedAtMeta =
      const VerificationMeta('authoritativeUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> authoritativeUpdatedAt =
      GeneratedColumn<DateTime>(
        'authoritative_updated_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    bikeId,
    serviceType,
    odometerKm,
    serviceDate,
    costInr,
    serviceNumber,
    maintenanceItems,
    workshop,
    notes,
    isScheduledRepair,
    pendingSync,
    updatedAt,
    authoritativeUpdatedAt,
    retryCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'service_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<ServiceRecordRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('bike_id')) {
      context.handle(
        _bikeIdMeta,
        bikeId.isAcceptableOrUnknown(data['bike_id']!, _bikeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bikeIdMeta);
    }
    if (data.containsKey('service_type')) {
      context.handle(
        _serviceTypeMeta,
        serviceType.isAcceptableOrUnknown(
          data['service_type']!,
          _serviceTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_serviceTypeMeta);
    }
    if (data.containsKey('odometer_km')) {
      context.handle(
        _odometerKmMeta,
        odometerKm.isAcceptableOrUnknown(data['odometer_km']!, _odometerKmMeta),
      );
    } else if (isInserting) {
      context.missing(_odometerKmMeta);
    }
    if (data.containsKey('service_date')) {
      context.handle(
        _serviceDateMeta,
        serviceDate.isAcceptableOrUnknown(
          data['service_date']!,
          _serviceDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_serviceDateMeta);
    }
    if (data.containsKey('cost_inr')) {
      context.handle(
        _costInrMeta,
        costInr.isAcceptableOrUnknown(data['cost_inr']!, _costInrMeta),
      );
    }
    if (data.containsKey('service_number')) {
      context.handle(
        _serviceNumberMeta,
        serviceNumber.isAcceptableOrUnknown(
          data['service_number']!,
          _serviceNumberMeta,
        ),
      );
    }
    if (data.containsKey('workshop')) {
      context.handle(
        _workshopMeta,
        workshop.isAcceptableOrUnknown(data['workshop']!, _workshopMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('is_scheduled_repair')) {
      context.handle(
        _isScheduledRepairMeta,
        isScheduledRepair.isAcceptableOrUnknown(
          data['is_scheduled_repair']!,
          _isScheduledRepairMeta,
        ),
      );
    }
    if (data.containsKey('pending_sync')) {
      context.handle(
        _pendingSyncMeta,
        pendingSync.isAcceptableOrUnknown(
          data['pending_sync']!,
          _pendingSyncMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('authoritative_updated_at')) {
      context.handle(
        _authoritativeUpdatedAtMeta,
        authoritativeUpdatedAt.isAcceptableOrUnknown(
          data['authoritative_updated_at']!,
          _authoritativeUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ServiceRecordRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ServiceRecordRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      bikeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bike_id'],
      )!,
      serviceType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}service_type'],
      )!,
      odometerKm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}odometer_km'],
      )!,
      serviceDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}service_date'],
      )!,
      costInr: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}cost_inr'],
      ),
      serviceNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}service_number'],
      ),
      maintenanceItems: $ServiceRecordsTable.$convertermaintenanceItems.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}maintenance_items'],
        )!,
      ),
      workshop: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workshop'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      isScheduledRepair: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_scheduled_repair'],
      ),
      pendingSync: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pending_sync'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      authoritativeUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}authoritative_updated_at'],
      ),
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
    );
  }

  @override
  $ServiceRecordsTable createAlias(String alias) {
    return $ServiceRecordsTable(attachedDatabase, alias);
  }

  static TypeConverter<List<dynamic>, String> $convertermaintenanceItems =
      const JsonListConverter();
}

class ServiceRecordRow extends DataClass
    implements Insertable<ServiceRecordRow> {
  /// UUID v4 generated locally at creation. Immutable primary key and the
  /// Firestore document ID used for idempotent sync retries.
  final String id;

  /// The bike this service belongs to. Required from v12: every row is
  /// written with the bikeId the repository's create() already receives
  /// as a required parameter. The queue parentPath carries the same
  /// value; this column makes it readable locally after the queue row
  /// is drained.
  final String bikeId;

  /// Free-text description of what was serviced. Required by
  /// firestore.rules.
  final String serviceType;

  /// Odometer reading in km at the time of the service.
  final int odometerKm;

  /// When the service happened. Stored as a Drift DateTime (epoch ms).
  final DateTime serviceDate;

  /// Total cost in Indian Rupees. Null when not recorded.
  final double? costInr;

  /// Which numbered service from the reference schedule this record
  /// fulfills, if known. Null for unscheduled work and older records.
  final int? serviceNumber;

  /// Reference-rule maintenance item identifiers serviced (T-305).
  /// JSON-encoded list of strings; empty for unscheduled work.
  final List<dynamic> maintenanceItems;

  /// Workshop or mechanic, free text. Null when not recorded.
  final String? workshop;

  /// Rider notes, free text. Null when not recorded.
  final String? notes;

  /// True for scheduled service, false for repair. Null when unknown.
  final bool? isScheduledRepair;

  /// True until the row has been successfully pushed to Firestore.
  /// New rows start pending; cleared after a confirmed server write.
  final bool pendingSync;

  /// Client-side last-write timestamp. Set at local commit; not updated on
  /// push. Distinct from the authoritative backend timestamp recorded on
  /// push.
  final DateTime updatedAt;

  /// Authoritative backend timestamp (T-301 D301-1 shape). Written ONLY
  /// from a successful BackendSyncWriter response, inside the same
  /// transaction that acknowledges the queue row. Null until the first
  /// backend push. Never generated from the device clock; never sent to
  /// the backend. Stored at SQLite second precision like every other
  /// dateTime() column; sub-second ties break by document id at pull time.
  final DateTime? authoritativeUpdatedAt;

  /// How many push attempts have been made for this row.
  final int retryCount;
  const ServiceRecordRow({
    required this.id,
    required this.bikeId,
    required this.serviceType,
    required this.odometerKm,
    required this.serviceDate,
    this.costInr,
    this.serviceNumber,
    required this.maintenanceItems,
    this.workshop,
    this.notes,
    this.isScheduledRepair,
    required this.pendingSync,
    required this.updatedAt,
    this.authoritativeUpdatedAt,
    required this.retryCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['bike_id'] = Variable<String>(bikeId);
    map['service_type'] = Variable<String>(serviceType);
    map['odometer_km'] = Variable<int>(odometerKm);
    map['service_date'] = Variable<DateTime>(serviceDate);
    if (!nullToAbsent || costInr != null) {
      map['cost_inr'] = Variable<double>(costInr);
    }
    if (!nullToAbsent || serviceNumber != null) {
      map['service_number'] = Variable<int>(serviceNumber);
    }
    {
      map['maintenance_items'] = Variable<String>(
        $ServiceRecordsTable.$convertermaintenanceItems.toSql(maintenanceItems),
      );
    }
    if (!nullToAbsent || workshop != null) {
      map['workshop'] = Variable<String>(workshop);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || isScheduledRepair != null) {
      map['is_scheduled_repair'] = Variable<bool>(isScheduledRepair);
    }
    map['pending_sync'] = Variable<bool>(pendingSync);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || authoritativeUpdatedAt != null) {
      map['authoritative_updated_at'] = Variable<DateTime>(
        authoritativeUpdatedAt,
      );
    }
    map['retry_count'] = Variable<int>(retryCount);
    return map;
  }

  ServiceRecordsCompanion toCompanion(bool nullToAbsent) {
    return ServiceRecordsCompanion(
      id: Value(id),
      bikeId: Value(bikeId),
      serviceType: Value(serviceType),
      odometerKm: Value(odometerKm),
      serviceDate: Value(serviceDate),
      costInr: costInr == null && nullToAbsent
          ? const Value.absent()
          : Value(costInr),
      serviceNumber: serviceNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(serviceNumber),
      maintenanceItems: Value(maintenanceItems),
      workshop: workshop == null && nullToAbsent
          ? const Value.absent()
          : Value(workshop),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      isScheduledRepair: isScheduledRepair == null && nullToAbsent
          ? const Value.absent()
          : Value(isScheduledRepair),
      pendingSync: Value(pendingSync),
      updatedAt: Value(updatedAt),
      authoritativeUpdatedAt: authoritativeUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(authoritativeUpdatedAt),
      retryCount: Value(retryCount),
    );
  }

  factory ServiceRecordRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ServiceRecordRow(
      id: serializer.fromJson<String>(json['id']),
      bikeId: serializer.fromJson<String>(json['bikeId']),
      serviceType: serializer.fromJson<String>(json['serviceType']),
      odometerKm: serializer.fromJson<int>(json['odometerKm']),
      serviceDate: serializer.fromJson<DateTime>(json['serviceDate']),
      costInr: serializer.fromJson<double?>(json['costInr']),
      serviceNumber: serializer.fromJson<int?>(json['serviceNumber']),
      maintenanceItems: serializer.fromJson<List<dynamic>>(
        json['maintenanceItems'],
      ),
      workshop: serializer.fromJson<String?>(json['workshop']),
      notes: serializer.fromJson<String?>(json['notes']),
      isScheduledRepair: serializer.fromJson<bool?>(json['isScheduledRepair']),
      pendingSync: serializer.fromJson<bool>(json['pendingSync']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      authoritativeUpdatedAt: serializer.fromJson<DateTime?>(
        json['authoritativeUpdatedAt'],
      ),
      retryCount: serializer.fromJson<int>(json['retryCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'bikeId': serializer.toJson<String>(bikeId),
      'serviceType': serializer.toJson<String>(serviceType),
      'odometerKm': serializer.toJson<int>(odometerKm),
      'serviceDate': serializer.toJson<DateTime>(serviceDate),
      'costInr': serializer.toJson<double?>(costInr),
      'serviceNumber': serializer.toJson<int?>(serviceNumber),
      'maintenanceItems': serializer.toJson<List<dynamic>>(maintenanceItems),
      'workshop': serializer.toJson<String?>(workshop),
      'notes': serializer.toJson<String?>(notes),
      'isScheduledRepair': serializer.toJson<bool?>(isScheduledRepair),
      'pendingSync': serializer.toJson<bool>(pendingSync),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'authoritativeUpdatedAt': serializer.toJson<DateTime?>(
        authoritativeUpdatedAt,
      ),
      'retryCount': serializer.toJson<int>(retryCount),
    };
  }

  ServiceRecordRow copyWith({
    String? id,
    String? bikeId,
    String? serviceType,
    int? odometerKm,
    DateTime? serviceDate,
    Value<double?> costInr = const Value.absent(),
    Value<int?> serviceNumber = const Value.absent(),
    List<dynamic>? maintenanceItems,
    Value<String?> workshop = const Value.absent(),
    Value<String?> notes = const Value.absent(),
    Value<bool?> isScheduledRepair = const Value.absent(),
    bool? pendingSync,
    DateTime? updatedAt,
    Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
    int? retryCount,
  }) => ServiceRecordRow(
    id: id ?? this.id,
    bikeId: bikeId ?? this.bikeId,
    serviceType: serviceType ?? this.serviceType,
    odometerKm: odometerKm ?? this.odometerKm,
    serviceDate: serviceDate ?? this.serviceDate,
    costInr: costInr.present ? costInr.value : this.costInr,
    serviceNumber: serviceNumber.present
        ? serviceNumber.value
        : this.serviceNumber,
    maintenanceItems: maintenanceItems ?? this.maintenanceItems,
    workshop: workshop.present ? workshop.value : this.workshop,
    notes: notes.present ? notes.value : this.notes,
    isScheduledRepair: isScheduledRepair.present
        ? isScheduledRepair.value
        : this.isScheduledRepair,
    pendingSync: pendingSync ?? this.pendingSync,
    updatedAt: updatedAt ?? this.updatedAt,
    authoritativeUpdatedAt: authoritativeUpdatedAt.present
        ? authoritativeUpdatedAt.value
        : this.authoritativeUpdatedAt,
    retryCount: retryCount ?? this.retryCount,
  );
  ServiceRecordRow copyWithCompanion(ServiceRecordsCompanion data) {
    return ServiceRecordRow(
      id: data.id.present ? data.id.value : this.id,
      bikeId: data.bikeId.present ? data.bikeId.value : this.bikeId,
      serviceType: data.serviceType.present
          ? data.serviceType.value
          : this.serviceType,
      odometerKm: data.odometerKm.present
          ? data.odometerKm.value
          : this.odometerKm,
      serviceDate: data.serviceDate.present
          ? data.serviceDate.value
          : this.serviceDate,
      costInr: data.costInr.present ? data.costInr.value : this.costInr,
      serviceNumber: data.serviceNumber.present
          ? data.serviceNumber.value
          : this.serviceNumber,
      maintenanceItems: data.maintenanceItems.present
          ? data.maintenanceItems.value
          : this.maintenanceItems,
      workshop: data.workshop.present ? data.workshop.value : this.workshop,
      notes: data.notes.present ? data.notes.value : this.notes,
      isScheduledRepair: data.isScheduledRepair.present
          ? data.isScheduledRepair.value
          : this.isScheduledRepair,
      pendingSync: data.pendingSync.present
          ? data.pendingSync.value
          : this.pendingSync,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      authoritativeUpdatedAt: data.authoritativeUpdatedAt.present
          ? data.authoritativeUpdatedAt.value
          : this.authoritativeUpdatedAt,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ServiceRecordRow(')
          ..write('id: $id, ')
          ..write('bikeId: $bikeId, ')
          ..write('serviceType: $serviceType, ')
          ..write('odometerKm: $odometerKm, ')
          ..write('serviceDate: $serviceDate, ')
          ..write('costInr: $costInr, ')
          ..write('serviceNumber: $serviceNumber, ')
          ..write('maintenanceItems: $maintenanceItems, ')
          ..write('workshop: $workshop, ')
          ..write('notes: $notes, ')
          ..write('isScheduledRepair: $isScheduledRepair, ')
          ..write('pendingSync: $pendingSync, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('authoritativeUpdatedAt: $authoritativeUpdatedAt, ')
          ..write('retryCount: $retryCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    bikeId,
    serviceType,
    odometerKm,
    serviceDate,
    costInr,
    serviceNumber,
    maintenanceItems,
    workshop,
    notes,
    isScheduledRepair,
    pendingSync,
    updatedAt,
    authoritativeUpdatedAt,
    retryCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ServiceRecordRow &&
          other.id == this.id &&
          other.bikeId == this.bikeId &&
          other.serviceType == this.serviceType &&
          other.odometerKm == this.odometerKm &&
          other.serviceDate == this.serviceDate &&
          other.costInr == this.costInr &&
          other.serviceNumber == this.serviceNumber &&
          other.maintenanceItems == this.maintenanceItems &&
          other.workshop == this.workshop &&
          other.notes == this.notes &&
          other.isScheduledRepair == this.isScheduledRepair &&
          other.pendingSync == this.pendingSync &&
          other.updatedAt == this.updatedAt &&
          other.authoritativeUpdatedAt == this.authoritativeUpdatedAt &&
          other.retryCount == this.retryCount);
}

class ServiceRecordsCompanion extends UpdateCompanion<ServiceRecordRow> {
  final Value<String> id;
  final Value<String> bikeId;
  final Value<String> serviceType;
  final Value<int> odometerKm;
  final Value<DateTime> serviceDate;
  final Value<double?> costInr;
  final Value<int?> serviceNumber;
  final Value<List<dynamic>> maintenanceItems;
  final Value<String?> workshop;
  final Value<String?> notes;
  final Value<bool?> isScheduledRepair;
  final Value<bool> pendingSync;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> authoritativeUpdatedAt;
  final Value<int> retryCount;
  final Value<int> rowid;
  const ServiceRecordsCompanion({
    this.id = const Value.absent(),
    this.bikeId = const Value.absent(),
    this.serviceType = const Value.absent(),
    this.odometerKm = const Value.absent(),
    this.serviceDate = const Value.absent(),
    this.costInr = const Value.absent(),
    this.serviceNumber = const Value.absent(),
    this.maintenanceItems = const Value.absent(),
    this.workshop = const Value.absent(),
    this.notes = const Value.absent(),
    this.isScheduledRepair = const Value.absent(),
    this.pendingSync = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.authoritativeUpdatedAt = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ServiceRecordsCompanion.insert({
    required String id,
    required String bikeId,
    required String serviceType,
    required int odometerKm,
    required DateTime serviceDate,
    this.costInr = const Value.absent(),
    this.serviceNumber = const Value.absent(),
    this.maintenanceItems = const Value.absent(),
    this.workshop = const Value.absent(),
    this.notes = const Value.absent(),
    this.isScheduledRepair = const Value.absent(),
    this.pendingSync = const Value.absent(),
    required DateTime updatedAt,
    this.authoritativeUpdatedAt = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       bikeId = Value(bikeId),
       serviceType = Value(serviceType),
       odometerKm = Value(odometerKm),
       serviceDate = Value(serviceDate),
       updatedAt = Value(updatedAt);
  static Insertable<ServiceRecordRow> custom({
    Expression<String>? id,
    Expression<String>? bikeId,
    Expression<String>? serviceType,
    Expression<int>? odometerKm,
    Expression<DateTime>? serviceDate,
    Expression<double>? costInr,
    Expression<int>? serviceNumber,
    Expression<String>? maintenanceItems,
    Expression<String>? workshop,
    Expression<String>? notes,
    Expression<bool>? isScheduledRepair,
    Expression<bool>? pendingSync,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? authoritativeUpdatedAt,
    Expression<int>? retryCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bikeId != null) 'bike_id': bikeId,
      if (serviceType != null) 'service_type': serviceType,
      if (odometerKm != null) 'odometer_km': odometerKm,
      if (serviceDate != null) 'service_date': serviceDate,
      if (costInr != null) 'cost_inr': costInr,
      if (serviceNumber != null) 'service_number': serviceNumber,
      if (maintenanceItems != null) 'maintenance_items': maintenanceItems,
      if (workshop != null) 'workshop': workshop,
      if (notes != null) 'notes': notes,
      if (isScheduledRepair != null) 'is_scheduled_repair': isScheduledRepair,
      if (pendingSync != null) 'pending_sync': pendingSync,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (authoritativeUpdatedAt != null)
        'authoritative_updated_at': authoritativeUpdatedAt,
      if (retryCount != null) 'retry_count': retryCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ServiceRecordsCompanion copyWith({
    Value<String>? id,
    Value<String>? bikeId,
    Value<String>? serviceType,
    Value<int>? odometerKm,
    Value<DateTime>? serviceDate,
    Value<double?>? costInr,
    Value<int?>? serviceNumber,
    Value<List<dynamic>>? maintenanceItems,
    Value<String?>? workshop,
    Value<String?>? notes,
    Value<bool?>? isScheduledRepair,
    Value<bool>? pendingSync,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? authoritativeUpdatedAt,
    Value<int>? retryCount,
    Value<int>? rowid,
  }) {
    return ServiceRecordsCompanion(
      id: id ?? this.id,
      bikeId: bikeId ?? this.bikeId,
      serviceType: serviceType ?? this.serviceType,
      odometerKm: odometerKm ?? this.odometerKm,
      serviceDate: serviceDate ?? this.serviceDate,
      costInr: costInr ?? this.costInr,
      serviceNumber: serviceNumber ?? this.serviceNumber,
      maintenanceItems: maintenanceItems ?? this.maintenanceItems,
      workshop: workshop ?? this.workshop,
      notes: notes ?? this.notes,
      isScheduledRepair: isScheduledRepair ?? this.isScheduledRepair,
      pendingSync: pendingSync ?? this.pendingSync,
      updatedAt: updatedAt ?? this.updatedAt,
      authoritativeUpdatedAt:
          authoritativeUpdatedAt ?? this.authoritativeUpdatedAt,
      retryCount: retryCount ?? this.retryCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (bikeId.present) {
      map['bike_id'] = Variable<String>(bikeId.value);
    }
    if (serviceType.present) {
      map['service_type'] = Variable<String>(serviceType.value);
    }
    if (odometerKm.present) {
      map['odometer_km'] = Variable<int>(odometerKm.value);
    }
    if (serviceDate.present) {
      map['service_date'] = Variable<DateTime>(serviceDate.value);
    }
    if (costInr.present) {
      map['cost_inr'] = Variable<double>(costInr.value);
    }
    if (serviceNumber.present) {
      map['service_number'] = Variable<int>(serviceNumber.value);
    }
    if (maintenanceItems.present) {
      map['maintenance_items'] = Variable<String>(
        $ServiceRecordsTable.$convertermaintenanceItems.toSql(
          maintenanceItems.value,
        ),
      );
    }
    if (workshop.present) {
      map['workshop'] = Variable<String>(workshop.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (isScheduledRepair.present) {
      map['is_scheduled_repair'] = Variable<bool>(isScheduledRepair.value);
    }
    if (pendingSync.present) {
      map['pending_sync'] = Variable<bool>(pendingSync.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (authoritativeUpdatedAt.present) {
      map['authoritative_updated_at'] = Variable<DateTime>(
        authoritativeUpdatedAt.value,
      );
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ServiceRecordsCompanion(')
          ..write('id: $id, ')
          ..write('bikeId: $bikeId, ')
          ..write('serviceType: $serviceType, ')
          ..write('odometerKm: $odometerKm, ')
          ..write('serviceDate: $serviceDate, ')
          ..write('costInr: $costInr, ')
          ..write('serviceNumber: $serviceNumber, ')
          ..write('maintenanceItems: $maintenanceItems, ')
          ..write('workshop: $workshop, ')
          ..write('notes: $notes, ')
          ..write('isScheduledRepair: $isScheduledRepair, ')
          ..write('pendingSync: $pendingSync, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('authoritativeUpdatedAt: $authoritativeUpdatedAt, ')
          ..write('retryCount: $retryCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RiderDocumentsTable extends RiderDocuments
    with TableInfo<$RiderDocumentsTable, DocumentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RiderDocumentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bikeIdMeta = const VerificationMeta('bikeId');
  @override
  late final GeneratedColumn<String> bikeId = GeneratedColumn<String>(
    'bike_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _docTypeMeta = const VerificationMeta(
    'docType',
  );
  @override
  late final GeneratedColumn<String> docType = GeneratedColumn<String>(
    'doc_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _docNumberMeta = const VerificationMeta(
    'docNumber',
  );
  @override
  late final GeneratedColumn<String> docNumber = GeneratedColumn<String>(
    'doc_number',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _issueDateMeta = const VerificationMeta(
    'issueDate',
  );
  @override
  late final GeneratedColumn<DateTime> issueDate = GeneratedColumn<DateTime>(
    'issue_date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiryDateMeta = const VerificationMeta(
    'expiryDate',
  );
  @override
  late final GeneratedColumn<DateTime> expiryDate = GeneratedColumn<DateTime>(
    'expiry_date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _claimNumberMeta = const VerificationMeta(
    'claimNumber',
  );
  @override
  late final GeneratedColumn<String> claimNumber = GeneratedColumn<String>(
    'claim_number',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _issuerMeta = const VerificationMeta('issuer');
  @override
  late final GeneratedColumn<String> issuer = GeneratedColumn<String>(
    'issuer',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<dynamic>, String> photoUrls =
      GeneratedColumn<String>(
        'photo_urls',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      ).withConverter<List<dynamic>>($RiderDocumentsTable.$converterphotoUrls);
  static const VerificationMeta _pendingSyncMeta = const VerificationMeta(
    'pendingSync',
  );
  @override
  late final GeneratedColumn<bool> pendingSync = GeneratedColumn<bool>(
    'pending_sync',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pending_sync" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authoritativeUpdatedAtMeta =
      const VerificationMeta('authoritativeUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> authoritativeUpdatedAt =
      GeneratedColumn<DateTime>(
        'authoritative_updated_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    bikeId,
    docType,
    docNumber,
    issueDate,
    expiryDate,
    claimNumber,
    issuer,
    photoUrls,
    pendingSync,
    updatedAt,
    authoritativeUpdatedAt,
    retryCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rider_documents';
  @override
  VerificationContext validateIntegrity(
    Insertable<DocumentRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('bike_id')) {
      context.handle(
        _bikeIdMeta,
        bikeId.isAcceptableOrUnknown(data['bike_id']!, _bikeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bikeIdMeta);
    }
    if (data.containsKey('doc_type')) {
      context.handle(
        _docTypeMeta,
        docType.isAcceptableOrUnknown(data['doc_type']!, _docTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_docTypeMeta);
    }
    if (data.containsKey('doc_number')) {
      context.handle(
        _docNumberMeta,
        docNumber.isAcceptableOrUnknown(data['doc_number']!, _docNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_docNumberMeta);
    }
    if (data.containsKey('issue_date')) {
      context.handle(
        _issueDateMeta,
        issueDate.isAcceptableOrUnknown(data['issue_date']!, _issueDateMeta),
      );
    } else if (isInserting) {
      context.missing(_issueDateMeta);
    }
    if (data.containsKey('expiry_date')) {
      context.handle(
        _expiryDateMeta,
        expiryDate.isAcceptableOrUnknown(data['expiry_date']!, _expiryDateMeta),
      );
    } else if (isInserting) {
      context.missing(_expiryDateMeta);
    }
    if (data.containsKey('claim_number')) {
      context.handle(
        _claimNumberMeta,
        claimNumber.isAcceptableOrUnknown(
          data['claim_number']!,
          _claimNumberMeta,
        ),
      );
    }
    if (data.containsKey('issuer')) {
      context.handle(
        _issuerMeta,
        issuer.isAcceptableOrUnknown(data['issuer']!, _issuerMeta),
      );
    }
    if (data.containsKey('pending_sync')) {
      context.handle(
        _pendingSyncMeta,
        pendingSync.isAcceptableOrUnknown(
          data['pending_sync']!,
          _pendingSyncMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('authoritative_updated_at')) {
      context.handle(
        _authoritativeUpdatedAtMeta,
        authoritativeUpdatedAt.isAcceptableOrUnknown(
          data['authoritative_updated_at']!,
          _authoritativeUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DocumentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DocumentRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      bikeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bike_id'],
      )!,
      docType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}doc_type'],
      )!,
      docNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}doc_number'],
      )!,
      issueDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}issue_date'],
      )!,
      expiryDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}expiry_date'],
      )!,
      claimNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}claim_number'],
      ),
      issuer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}issuer'],
      ),
      photoUrls: $RiderDocumentsTable.$converterphotoUrls.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}photo_urls'],
        )!,
      ),
      pendingSync: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pending_sync'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      authoritativeUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}authoritative_updated_at'],
      ),
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
    );
  }

  @override
  $RiderDocumentsTable createAlias(String alias) {
    return $RiderDocumentsTable(attachedDatabase, alias);
  }

  static TypeConverter<List<dynamic>, String> $converterphotoUrls =
      const JsonListConverter();
}

class DocumentRow extends DataClass implements Insertable<DocumentRow> {
  /// UUID v4 generated locally at creation. Immutable primary key and the
  /// Firestore document ID used for idempotent sync retries.
  final String id;

  /// The bike this document belongs to. Required: every row is written
  /// with the bikeId the repository's create() already receives as a
  /// required parameter.
  final String bikeId;

  /// `insurance` | `puc` | `registration`. Stored slug; validated on
  /// write by the repository, not by a CHECK (keeps the migration
  /// surface minimal and future types addable without schema work).
  final String docType;

  /// Document number, exactly as entered. Never normalized.
  final String docNumber;
  final DateTime issueDate;
  final DateTime expiryDate;

  /// Insurance claim number. Null for non-insurance documents.
  final String? claimNumber;

  /// Insurer or authority, free text. Null when not recorded.
  final String? issuer;

  /// Photo references, JSON-encoded list. Empty when none.
  final List<dynamic> photoUrls;

  /// True until the row has been successfully pushed to Firestore.
  /// New rows start pending; cleared after a confirmed server write.
  final bool pendingSync;

  /// Client-side last-write timestamp. Set at local commit; not updated on
  /// push.
  final DateTime updatedAt;

  /// Authoritative backend timestamp. Written ONLY from a successful
  /// BackendSyncWriter response, inside the same transaction that
  /// acknowledges the queue row. Null until the first backend push.
  /// Never generated from the device clock; never sent to the backend.
  final DateTime? authoritativeUpdatedAt;

  /// How many push attempts have been made for this row.
  final int retryCount;
  const DocumentRow({
    required this.id,
    required this.bikeId,
    required this.docType,
    required this.docNumber,
    required this.issueDate,
    required this.expiryDate,
    this.claimNumber,
    this.issuer,
    required this.photoUrls,
    required this.pendingSync,
    required this.updatedAt,
    this.authoritativeUpdatedAt,
    required this.retryCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['bike_id'] = Variable<String>(bikeId);
    map['doc_type'] = Variable<String>(docType);
    map['doc_number'] = Variable<String>(docNumber);
    map['issue_date'] = Variable<DateTime>(issueDate);
    map['expiry_date'] = Variable<DateTime>(expiryDate);
    if (!nullToAbsent || claimNumber != null) {
      map['claim_number'] = Variable<String>(claimNumber);
    }
    if (!nullToAbsent || issuer != null) {
      map['issuer'] = Variable<String>(issuer);
    }
    {
      map['photo_urls'] = Variable<String>(
        $RiderDocumentsTable.$converterphotoUrls.toSql(photoUrls),
      );
    }
    map['pending_sync'] = Variable<bool>(pendingSync);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || authoritativeUpdatedAt != null) {
      map['authoritative_updated_at'] = Variable<DateTime>(
        authoritativeUpdatedAt,
      );
    }
    map['retry_count'] = Variable<int>(retryCount);
    return map;
  }

  RiderDocumentsCompanion toCompanion(bool nullToAbsent) {
    return RiderDocumentsCompanion(
      id: Value(id),
      bikeId: Value(bikeId),
      docType: Value(docType),
      docNumber: Value(docNumber),
      issueDate: Value(issueDate),
      expiryDate: Value(expiryDate),
      claimNumber: claimNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(claimNumber),
      issuer: issuer == null && nullToAbsent
          ? const Value.absent()
          : Value(issuer),
      photoUrls: Value(photoUrls),
      pendingSync: Value(pendingSync),
      updatedAt: Value(updatedAt),
      authoritativeUpdatedAt: authoritativeUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(authoritativeUpdatedAt),
      retryCount: Value(retryCount),
    );
  }

  factory DocumentRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DocumentRow(
      id: serializer.fromJson<String>(json['id']),
      bikeId: serializer.fromJson<String>(json['bikeId']),
      docType: serializer.fromJson<String>(json['docType']),
      docNumber: serializer.fromJson<String>(json['docNumber']),
      issueDate: serializer.fromJson<DateTime>(json['issueDate']),
      expiryDate: serializer.fromJson<DateTime>(json['expiryDate']),
      claimNumber: serializer.fromJson<String?>(json['claimNumber']),
      issuer: serializer.fromJson<String?>(json['issuer']),
      photoUrls: serializer.fromJson<List<dynamic>>(json['photoUrls']),
      pendingSync: serializer.fromJson<bool>(json['pendingSync']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      authoritativeUpdatedAt: serializer.fromJson<DateTime?>(
        json['authoritativeUpdatedAt'],
      ),
      retryCount: serializer.fromJson<int>(json['retryCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'bikeId': serializer.toJson<String>(bikeId),
      'docType': serializer.toJson<String>(docType),
      'docNumber': serializer.toJson<String>(docNumber),
      'issueDate': serializer.toJson<DateTime>(issueDate),
      'expiryDate': serializer.toJson<DateTime>(expiryDate),
      'claimNumber': serializer.toJson<String?>(claimNumber),
      'issuer': serializer.toJson<String?>(issuer),
      'photoUrls': serializer.toJson<List<dynamic>>(photoUrls),
      'pendingSync': serializer.toJson<bool>(pendingSync),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'authoritativeUpdatedAt': serializer.toJson<DateTime?>(
        authoritativeUpdatedAt,
      ),
      'retryCount': serializer.toJson<int>(retryCount),
    };
  }

  DocumentRow copyWith({
    String? id,
    String? bikeId,
    String? docType,
    String? docNumber,
    DateTime? issueDate,
    DateTime? expiryDate,
    Value<String?> claimNumber = const Value.absent(),
    Value<String?> issuer = const Value.absent(),
    List<dynamic>? photoUrls,
    bool? pendingSync,
    DateTime? updatedAt,
    Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
    int? retryCount,
  }) => DocumentRow(
    id: id ?? this.id,
    bikeId: bikeId ?? this.bikeId,
    docType: docType ?? this.docType,
    docNumber: docNumber ?? this.docNumber,
    issueDate: issueDate ?? this.issueDate,
    expiryDate: expiryDate ?? this.expiryDate,
    claimNumber: claimNumber.present ? claimNumber.value : this.claimNumber,
    issuer: issuer.present ? issuer.value : this.issuer,
    photoUrls: photoUrls ?? this.photoUrls,
    pendingSync: pendingSync ?? this.pendingSync,
    updatedAt: updatedAt ?? this.updatedAt,
    authoritativeUpdatedAt: authoritativeUpdatedAt.present
        ? authoritativeUpdatedAt.value
        : this.authoritativeUpdatedAt,
    retryCount: retryCount ?? this.retryCount,
  );
  DocumentRow copyWithCompanion(RiderDocumentsCompanion data) {
    return DocumentRow(
      id: data.id.present ? data.id.value : this.id,
      bikeId: data.bikeId.present ? data.bikeId.value : this.bikeId,
      docType: data.docType.present ? data.docType.value : this.docType,
      docNumber: data.docNumber.present ? data.docNumber.value : this.docNumber,
      issueDate: data.issueDate.present ? data.issueDate.value : this.issueDate,
      expiryDate: data.expiryDate.present
          ? data.expiryDate.value
          : this.expiryDate,
      claimNumber: data.claimNumber.present
          ? data.claimNumber.value
          : this.claimNumber,
      issuer: data.issuer.present ? data.issuer.value : this.issuer,
      photoUrls: data.photoUrls.present ? data.photoUrls.value : this.photoUrls,
      pendingSync: data.pendingSync.present
          ? data.pendingSync.value
          : this.pendingSync,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      authoritativeUpdatedAt: data.authoritativeUpdatedAt.present
          ? data.authoritativeUpdatedAt.value
          : this.authoritativeUpdatedAt,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DocumentRow(')
          ..write('id: $id, ')
          ..write('bikeId: $bikeId, ')
          ..write('docType: $docType, ')
          ..write('docNumber: $docNumber, ')
          ..write('issueDate: $issueDate, ')
          ..write('expiryDate: $expiryDate, ')
          ..write('claimNumber: $claimNumber, ')
          ..write('issuer: $issuer, ')
          ..write('photoUrls: $photoUrls, ')
          ..write('pendingSync: $pendingSync, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('authoritativeUpdatedAt: $authoritativeUpdatedAt, ')
          ..write('retryCount: $retryCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    bikeId,
    docType,
    docNumber,
    issueDate,
    expiryDate,
    claimNumber,
    issuer,
    photoUrls,
    pendingSync,
    updatedAt,
    authoritativeUpdatedAt,
    retryCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DocumentRow &&
          other.id == this.id &&
          other.bikeId == this.bikeId &&
          other.docType == this.docType &&
          other.docNumber == this.docNumber &&
          other.issueDate == this.issueDate &&
          other.expiryDate == this.expiryDate &&
          other.claimNumber == this.claimNumber &&
          other.issuer == this.issuer &&
          other.photoUrls == this.photoUrls &&
          other.pendingSync == this.pendingSync &&
          other.updatedAt == this.updatedAt &&
          other.authoritativeUpdatedAt == this.authoritativeUpdatedAt &&
          other.retryCount == this.retryCount);
}

class RiderDocumentsCompanion extends UpdateCompanion<DocumentRow> {
  final Value<String> id;
  final Value<String> bikeId;
  final Value<String> docType;
  final Value<String> docNumber;
  final Value<DateTime> issueDate;
  final Value<DateTime> expiryDate;
  final Value<String?> claimNumber;
  final Value<String?> issuer;
  final Value<List<dynamic>> photoUrls;
  final Value<bool> pendingSync;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> authoritativeUpdatedAt;
  final Value<int> retryCount;
  final Value<int> rowid;
  const RiderDocumentsCompanion({
    this.id = const Value.absent(),
    this.bikeId = const Value.absent(),
    this.docType = const Value.absent(),
    this.docNumber = const Value.absent(),
    this.issueDate = const Value.absent(),
    this.expiryDate = const Value.absent(),
    this.claimNumber = const Value.absent(),
    this.issuer = const Value.absent(),
    this.photoUrls = const Value.absent(),
    this.pendingSync = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.authoritativeUpdatedAt = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RiderDocumentsCompanion.insert({
    required String id,
    required String bikeId,
    required String docType,
    required String docNumber,
    required DateTime issueDate,
    required DateTime expiryDate,
    this.claimNumber = const Value.absent(),
    this.issuer = const Value.absent(),
    this.photoUrls = const Value.absent(),
    this.pendingSync = const Value.absent(),
    required DateTime updatedAt,
    this.authoritativeUpdatedAt = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       bikeId = Value(bikeId),
       docType = Value(docType),
       docNumber = Value(docNumber),
       issueDate = Value(issueDate),
       expiryDate = Value(expiryDate),
       updatedAt = Value(updatedAt);
  static Insertable<DocumentRow> custom({
    Expression<String>? id,
    Expression<String>? bikeId,
    Expression<String>? docType,
    Expression<String>? docNumber,
    Expression<DateTime>? issueDate,
    Expression<DateTime>? expiryDate,
    Expression<String>? claimNumber,
    Expression<String>? issuer,
    Expression<String>? photoUrls,
    Expression<bool>? pendingSync,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? authoritativeUpdatedAt,
    Expression<int>? retryCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bikeId != null) 'bike_id': bikeId,
      if (docType != null) 'doc_type': docType,
      if (docNumber != null) 'doc_number': docNumber,
      if (issueDate != null) 'issue_date': issueDate,
      if (expiryDate != null) 'expiry_date': expiryDate,
      if (claimNumber != null) 'claim_number': claimNumber,
      if (issuer != null) 'issuer': issuer,
      if (photoUrls != null) 'photo_urls': photoUrls,
      if (pendingSync != null) 'pending_sync': pendingSync,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (authoritativeUpdatedAt != null)
        'authoritative_updated_at': authoritativeUpdatedAt,
      if (retryCount != null) 'retry_count': retryCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RiderDocumentsCompanion copyWith({
    Value<String>? id,
    Value<String>? bikeId,
    Value<String>? docType,
    Value<String>? docNumber,
    Value<DateTime>? issueDate,
    Value<DateTime>? expiryDate,
    Value<String?>? claimNumber,
    Value<String?>? issuer,
    Value<List<dynamic>>? photoUrls,
    Value<bool>? pendingSync,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? authoritativeUpdatedAt,
    Value<int>? retryCount,
    Value<int>? rowid,
  }) {
    return RiderDocumentsCompanion(
      id: id ?? this.id,
      bikeId: bikeId ?? this.bikeId,
      docType: docType ?? this.docType,
      docNumber: docNumber ?? this.docNumber,
      issueDate: issueDate ?? this.issueDate,
      expiryDate: expiryDate ?? this.expiryDate,
      claimNumber: claimNumber ?? this.claimNumber,
      issuer: issuer ?? this.issuer,
      photoUrls: photoUrls ?? this.photoUrls,
      pendingSync: pendingSync ?? this.pendingSync,
      updatedAt: updatedAt ?? this.updatedAt,
      authoritativeUpdatedAt:
          authoritativeUpdatedAt ?? this.authoritativeUpdatedAt,
      retryCount: retryCount ?? this.retryCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (bikeId.present) {
      map['bike_id'] = Variable<String>(bikeId.value);
    }
    if (docType.present) {
      map['doc_type'] = Variable<String>(docType.value);
    }
    if (docNumber.present) {
      map['doc_number'] = Variable<String>(docNumber.value);
    }
    if (issueDate.present) {
      map['issue_date'] = Variable<DateTime>(issueDate.value);
    }
    if (expiryDate.present) {
      map['expiry_date'] = Variable<DateTime>(expiryDate.value);
    }
    if (claimNumber.present) {
      map['claim_number'] = Variable<String>(claimNumber.value);
    }
    if (issuer.present) {
      map['issuer'] = Variable<String>(issuer.value);
    }
    if (photoUrls.present) {
      map['photo_urls'] = Variable<String>(
        $RiderDocumentsTable.$converterphotoUrls.toSql(photoUrls.value),
      );
    }
    if (pendingSync.present) {
      map['pending_sync'] = Variable<bool>(pendingSync.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (authoritativeUpdatedAt.present) {
      map['authoritative_updated_at'] = Variable<DateTime>(
        authoritativeUpdatedAt.value,
      );
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RiderDocumentsCompanion(')
          ..write('id: $id, ')
          ..write('bikeId: $bikeId, ')
          ..write('docType: $docType, ')
          ..write('docNumber: $docNumber, ')
          ..write('issueDate: $issueDate, ')
          ..write('expiryDate: $expiryDate, ')
          ..write('claimNumber: $claimNumber, ')
          ..write('issuer: $issuer, ')
          ..write('photoUrls: $photoUrls, ')
          ..write('pendingSync: $pendingSync, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('authoritativeUpdatedAt: $authoritativeUpdatedAt, ')
          ..write('retryCount: $retryCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RidesTable extends Rides with TableInfo<$RidesTable, RideRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RidesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bikeIdMeta = const VerificationMeta('bikeId');
  @override
  late final GeneratedColumn<String> bikeId = GeneratedColumn<String>(
    'bike_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _distanceKmMeta = const VerificationMeta(
    'distanceKm',
  );
  @override
  late final GeneratedColumn<double> distanceKm = GeneratedColumn<double>(
    'distance_km',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackBlobMeta = const VerificationMeta(
    'trackBlob',
  );
  @override
  late final GeneratedColumn<String> trackBlob = GeneratedColumn<String>(
    'track_blob',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pointCountMeta = const VerificationMeta(
    'pointCount',
  );
  @override
  late final GeneratedColumn<int> pointCount = GeneratedColumn<int>(
    'point_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _pendingSyncMeta = const VerificationMeta(
    'pendingSync',
  );
  @override
  late final GeneratedColumn<bool> pendingSync = GeneratedColumn<bool>(
    'pending_sync',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pending_sync" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authoritativeUpdatedAtMeta =
      const VerificationMeta('authoritativeUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> authoritativeUpdatedAt =
      GeneratedColumn<DateTime>(
        'authoritative_updated_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    bikeId,
    status,
    startedAt,
    endedAt,
    distanceKm,
    trackBlob,
    pointCount,
    pendingSync,
    updatedAt,
    authoritativeUpdatedAt,
    retryCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rides';
  @override
  VerificationContext validateIntegrity(
    Insertable<RideRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('bike_id')) {
      context.handle(
        _bikeIdMeta,
        bikeId.isAcceptableOrUnknown(data['bike_id']!, _bikeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bikeIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('distance_km')) {
      context.handle(
        _distanceKmMeta,
        distanceKm.isAcceptableOrUnknown(data['distance_km']!, _distanceKmMeta),
      );
    }
    if (data.containsKey('track_blob')) {
      context.handle(
        _trackBlobMeta,
        trackBlob.isAcceptableOrUnknown(data['track_blob']!, _trackBlobMeta),
      );
    }
    if (data.containsKey('point_count')) {
      context.handle(
        _pointCountMeta,
        pointCount.isAcceptableOrUnknown(data['point_count']!, _pointCountMeta),
      );
    }
    if (data.containsKey('pending_sync')) {
      context.handle(
        _pendingSyncMeta,
        pendingSync.isAcceptableOrUnknown(
          data['pending_sync']!,
          _pendingSyncMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('authoritative_updated_at')) {
      context.handle(
        _authoritativeUpdatedAtMeta,
        authoritativeUpdatedAt.isAcceptableOrUnknown(
          data['authoritative_updated_at']!,
          _authoritativeUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RideRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RideRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      bikeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bike_id'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ended_at'],
      ),
      distanceKm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_km'],
      ),
      trackBlob: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_blob'],
      ),
      pointCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}point_count'],
      )!,
      pendingSync: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pending_sync'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      authoritativeUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}authoritative_updated_at'],
      ),
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
    );
  }

  @override
  $RidesTable createAlias(String alias) {
    return $RidesTable(attachedDatabase, alias);
  }
}

class RideRow extends DataClass implements Insertable<RideRow> {
  /// UUID v4 generated locally at creation. Immutable primary key and the
  /// Firestore document ID used for idempotent sync retries.
  final String id;

  /// The bike this ride belongs to. Required: every row is written with
  /// the bikeId the recorder already holds, like ServiceRecords.
  final String bikeId;

  /// One of the `rideStatus*` slugs. Starts `recording`; T-402 moves it
  /// to `interrupted` on killed-session recovery; T-403 moves it to
  /// `finalized` on stop.
  final String status;

  /// When the rider started recording (device clock at start tap).
  final DateTime startedAt;

  /// When the rider stopped recording. Null while recording or
  /// interrupted; set once at finalization.
  final DateTime? endedAt;

  /// Computed distance in km (T-403, from retained raw points). Null
  /// until finalization.
  final double? distanceKm;

  /// Compressed track blob (T-403): base64 of the gzipped JSON point
  /// track, written once at finalization alongside [distanceKm].
  /// Null until finalization. The points table stays the replay
  /// source (T-403 D1); this column is only the pushed transport, so
  /// it is never read back for display or recomputation.
  final String? trackBlob;

  /// Denormalized point count, maintained in the same transaction as
  /// point inserts. Powers orphan detection and the T-401 point-count
  /// check without counting rows; the points table stays authoritative
  /// and this column must equal its row count.
  final int pointCount;

  /// True until the row has been successfully pushed to Firestore.
  /// New rows start pending; cleared after a confirmed server write.
  final bool pendingSync;

  /// Client-side last-write timestamp. Set at local commit; not updated on
  /// push.
  final DateTime updatedAt;

  /// Authoritative backend timestamp. Written ONLY from a successful
  /// BackendSyncWriter response, inside the same transaction that
  /// acknowledges the queue row. Null until the first backend push.
  /// Never generated from the device clock; never sent to the backend.
  final DateTime? authoritativeUpdatedAt;

  /// How many push attempts have been made for this row.
  final int retryCount;
  const RideRow({
    required this.id,
    required this.bikeId,
    required this.status,
    required this.startedAt,
    this.endedAt,
    this.distanceKm,
    this.trackBlob,
    required this.pointCount,
    required this.pendingSync,
    required this.updatedAt,
    this.authoritativeUpdatedAt,
    required this.retryCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['bike_id'] = Variable<String>(bikeId);
    map['status'] = Variable<String>(status);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    if (!nullToAbsent || distanceKm != null) {
      map['distance_km'] = Variable<double>(distanceKm);
    }
    if (!nullToAbsent || trackBlob != null) {
      map['track_blob'] = Variable<String>(trackBlob);
    }
    map['point_count'] = Variable<int>(pointCount);
    map['pending_sync'] = Variable<bool>(pendingSync);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || authoritativeUpdatedAt != null) {
      map['authoritative_updated_at'] = Variable<DateTime>(
        authoritativeUpdatedAt,
      );
    }
    map['retry_count'] = Variable<int>(retryCount);
    return map;
  }

  RidesCompanion toCompanion(bool nullToAbsent) {
    return RidesCompanion(
      id: Value(id),
      bikeId: Value(bikeId),
      status: Value(status),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      distanceKm: distanceKm == null && nullToAbsent
          ? const Value.absent()
          : Value(distanceKm),
      trackBlob: trackBlob == null && nullToAbsent
          ? const Value.absent()
          : Value(trackBlob),
      pointCount: Value(pointCount),
      pendingSync: Value(pendingSync),
      updatedAt: Value(updatedAt),
      authoritativeUpdatedAt: authoritativeUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(authoritativeUpdatedAt),
      retryCount: Value(retryCount),
    );
  }

  factory RideRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RideRow(
      id: serializer.fromJson<String>(json['id']),
      bikeId: serializer.fromJson<String>(json['bikeId']),
      status: serializer.fromJson<String>(json['status']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      distanceKm: serializer.fromJson<double?>(json['distanceKm']),
      trackBlob: serializer.fromJson<String?>(json['trackBlob']),
      pointCount: serializer.fromJson<int>(json['pointCount']),
      pendingSync: serializer.fromJson<bool>(json['pendingSync']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      authoritativeUpdatedAt: serializer.fromJson<DateTime?>(
        json['authoritativeUpdatedAt'],
      ),
      retryCount: serializer.fromJson<int>(json['retryCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'bikeId': serializer.toJson<String>(bikeId),
      'status': serializer.toJson<String>(status),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'distanceKm': serializer.toJson<double?>(distanceKm),
      'trackBlob': serializer.toJson<String?>(trackBlob),
      'pointCount': serializer.toJson<int>(pointCount),
      'pendingSync': serializer.toJson<bool>(pendingSync),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'authoritativeUpdatedAt': serializer.toJson<DateTime?>(
        authoritativeUpdatedAt,
      ),
      'retryCount': serializer.toJson<int>(retryCount),
    };
  }

  RideRow copyWith({
    String? id,
    String? bikeId,
    String? status,
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    Value<double?> distanceKm = const Value.absent(),
    Value<String?> trackBlob = const Value.absent(),
    int? pointCount,
    bool? pendingSync,
    DateTime? updatedAt,
    Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
    int? retryCount,
  }) => RideRow(
    id: id ?? this.id,
    bikeId: bikeId ?? this.bikeId,
    status: status ?? this.status,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    distanceKm: distanceKm.present ? distanceKm.value : this.distanceKm,
    trackBlob: trackBlob.present ? trackBlob.value : this.trackBlob,
    pointCount: pointCount ?? this.pointCount,
    pendingSync: pendingSync ?? this.pendingSync,
    updatedAt: updatedAt ?? this.updatedAt,
    authoritativeUpdatedAt: authoritativeUpdatedAt.present
        ? authoritativeUpdatedAt.value
        : this.authoritativeUpdatedAt,
    retryCount: retryCount ?? this.retryCount,
  );
  RideRow copyWithCompanion(RidesCompanion data) {
    return RideRow(
      id: data.id.present ? data.id.value : this.id,
      bikeId: data.bikeId.present ? data.bikeId.value : this.bikeId,
      status: data.status.present ? data.status.value : this.status,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      distanceKm: data.distanceKm.present
          ? data.distanceKm.value
          : this.distanceKm,
      trackBlob: data.trackBlob.present ? data.trackBlob.value : this.trackBlob,
      pointCount: data.pointCount.present
          ? data.pointCount.value
          : this.pointCount,
      pendingSync: data.pendingSync.present
          ? data.pendingSync.value
          : this.pendingSync,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      authoritativeUpdatedAt: data.authoritativeUpdatedAt.present
          ? data.authoritativeUpdatedAt.value
          : this.authoritativeUpdatedAt,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RideRow(')
          ..write('id: $id, ')
          ..write('bikeId: $bikeId, ')
          ..write('status: $status, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('trackBlob: $trackBlob, ')
          ..write('pointCount: $pointCount, ')
          ..write('pendingSync: $pendingSync, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('authoritativeUpdatedAt: $authoritativeUpdatedAt, ')
          ..write('retryCount: $retryCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    bikeId,
    status,
    startedAt,
    endedAt,
    distanceKm,
    trackBlob,
    pointCount,
    pendingSync,
    updatedAt,
    authoritativeUpdatedAt,
    retryCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RideRow &&
          other.id == this.id &&
          other.bikeId == this.bikeId &&
          other.status == this.status &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.distanceKm == this.distanceKm &&
          other.trackBlob == this.trackBlob &&
          other.pointCount == this.pointCount &&
          other.pendingSync == this.pendingSync &&
          other.updatedAt == this.updatedAt &&
          other.authoritativeUpdatedAt == this.authoritativeUpdatedAt &&
          other.retryCount == this.retryCount);
}

class RidesCompanion extends UpdateCompanion<RideRow> {
  final Value<String> id;
  final Value<String> bikeId;
  final Value<String> status;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<double?> distanceKm;
  final Value<String?> trackBlob;
  final Value<int> pointCount;
  final Value<bool> pendingSync;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> authoritativeUpdatedAt;
  final Value<int> retryCount;
  final Value<int> rowid;
  const RidesCompanion({
    this.id = const Value.absent(),
    this.bikeId = const Value.absent(),
    this.status = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.distanceKm = const Value.absent(),
    this.trackBlob = const Value.absent(),
    this.pointCount = const Value.absent(),
    this.pendingSync = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.authoritativeUpdatedAt = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RidesCompanion.insert({
    required String id,
    required String bikeId,
    required String status,
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.distanceKm = const Value.absent(),
    this.trackBlob = const Value.absent(),
    this.pointCount = const Value.absent(),
    this.pendingSync = const Value.absent(),
    required DateTime updatedAt,
    this.authoritativeUpdatedAt = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       bikeId = Value(bikeId),
       status = Value(status),
       startedAt = Value(startedAt),
       updatedAt = Value(updatedAt);
  static Insertable<RideRow> custom({
    Expression<String>? id,
    Expression<String>? bikeId,
    Expression<String>? status,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<double>? distanceKm,
    Expression<String>? trackBlob,
    Expression<int>? pointCount,
    Expression<bool>? pendingSync,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? authoritativeUpdatedAt,
    Expression<int>? retryCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bikeId != null) 'bike_id': bikeId,
      if (status != null) 'status': status,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (distanceKm != null) 'distance_km': distanceKm,
      if (trackBlob != null) 'track_blob': trackBlob,
      if (pointCount != null) 'point_count': pointCount,
      if (pendingSync != null) 'pending_sync': pendingSync,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (authoritativeUpdatedAt != null)
        'authoritative_updated_at': authoritativeUpdatedAt,
      if (retryCount != null) 'retry_count': retryCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RidesCompanion copyWith({
    Value<String>? id,
    Value<String>? bikeId,
    Value<String>? status,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<double?>? distanceKm,
    Value<String?>? trackBlob,
    Value<int>? pointCount,
    Value<bool>? pendingSync,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? authoritativeUpdatedAt,
    Value<int>? retryCount,
    Value<int>? rowid,
  }) {
    return RidesCompanion(
      id: id ?? this.id,
      bikeId: bikeId ?? this.bikeId,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      distanceKm: distanceKm ?? this.distanceKm,
      trackBlob: trackBlob ?? this.trackBlob,
      pointCount: pointCount ?? this.pointCount,
      pendingSync: pendingSync ?? this.pendingSync,
      updatedAt: updatedAt ?? this.updatedAt,
      authoritativeUpdatedAt:
          authoritativeUpdatedAt ?? this.authoritativeUpdatedAt,
      retryCount: retryCount ?? this.retryCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (bikeId.present) {
      map['bike_id'] = Variable<String>(bikeId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (distanceKm.present) {
      map['distance_km'] = Variable<double>(distanceKm.value);
    }
    if (trackBlob.present) {
      map['track_blob'] = Variable<String>(trackBlob.value);
    }
    if (pointCount.present) {
      map['point_count'] = Variable<int>(pointCount.value);
    }
    if (pendingSync.present) {
      map['pending_sync'] = Variable<bool>(pendingSync.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (authoritativeUpdatedAt.present) {
      map['authoritative_updated_at'] = Variable<DateTime>(
        authoritativeUpdatedAt.value,
      );
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RidesCompanion(')
          ..write('id: $id, ')
          ..write('bikeId: $bikeId, ')
          ..write('status: $status, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('trackBlob: $trackBlob, ')
          ..write('pointCount: $pointCount, ')
          ..write('pendingSync: $pendingSync, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('authoritativeUpdatedAt: $authoritativeUpdatedAt, ')
          ..write('retryCount: $retryCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RidePointsTable extends RidePoints
    with TableInfo<$RidePointsTable, RidePointRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RidePointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _rideIdMeta = const VerificationMeta('rideId');
  @override
  late final GeneratedColumn<String> rideId = GeneratedColumn<String>(
    'ride_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
    'latitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
    'longitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accuracyMetersMeta = const VerificationMeta(
    'accuracyMeters',
  );
  @override
  late final GeneratedColumn<double> accuracyMeters = GeneratedColumn<double>(
    'accuracy_meters',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _altitudeMetersMeta = const VerificationMeta(
    'altitudeMeters',
  );
  @override
  late final GeneratedColumn<double> altitudeMeters = GeneratedColumn<double>(
    'altitude_meters',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _providerTimestampMeta = const VerificationMeta(
    'providerTimestamp',
  );
  @override
  late final GeneratedColumn<DateTime> providerTimestamp =
      GeneratedColumn<DateTime>(
        'provider_timestamp',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _observedAtMeta = const VerificationMeta(
    'observedAt',
  );
  @override
  late final GeneratedColumn<DateTime> observedAt = GeneratedColumn<DateTime>(
    'observed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    rideId,
    sequence,
    latitude,
    longitude,
    accuracyMeters,
    altitudeMeters,
    providerTimestamp,
    observedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ride_points';
  @override
  VerificationContext validateIntegrity(
    Insertable<RidePointRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ride_id')) {
      context.handle(
        _rideIdMeta,
        rideId.isAcceptableOrUnknown(data['ride_id']!, _rideIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rideIdMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    } else if (isInserting) {
      context.missing(_sequenceMeta);
    }
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('accuracy_meters')) {
      context.handle(
        _accuracyMetersMeta,
        accuracyMeters.isAcceptableOrUnknown(
          data['accuracy_meters']!,
          _accuracyMetersMeta,
        ),
      );
    }
    if (data.containsKey('altitude_meters')) {
      context.handle(
        _altitudeMetersMeta,
        altitudeMeters.isAcceptableOrUnknown(
          data['altitude_meters']!,
          _altitudeMetersMeta,
        ),
      );
    }
    if (data.containsKey('provider_timestamp')) {
      context.handle(
        _providerTimestampMeta,
        providerTimestamp.isAcceptableOrUnknown(
          data['provider_timestamp']!,
          _providerTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_providerTimestampMeta);
    }
    if (data.containsKey('observed_at')) {
      context.handle(
        _observedAtMeta,
        observedAt.isAcceptableOrUnknown(data['observed_at']!, _observedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_observedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {rideId, sequence};
  @override
  RidePointRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RidePointRow(
      rideId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ride_id'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}latitude'],
      )!,
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}longitude'],
      )!,
      accuracyMeters: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy_meters'],
      ),
      altitudeMeters: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude_meters'],
      ),
      providerTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}provider_timestamp'],
      )!,
      observedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}observed_at'],
      )!,
    );
  }

  @override
  $RidePointsTable createAlias(String alias) {
    return $RidePointsTable(attachedDatabase, alias);
  }
}

class RidePointRow extends DataClass implements Insertable<RidePointRow> {
  /// The ride this point belongs to. Part of the composite primary key
  /// below (no separate auto-increment id: identity IS ride + sequence).
  final String rideId;

  /// Durable per-ride sequence, 1-based, strictly increasing in
  /// acquisition order, assigned by the recorder when it processes each
  /// fix — never derived from timestamps, which the GPS Spike showed can
  /// arrive out of order across callbacks. Ordering queries use this
  /// column only. The composite PK rejects an accidental duplicate
  /// insert of the same sequence.
  final int sequence;

  /// WGS84 position. Required: a fix without coordinates is not a point.
  final double latitude;
  final double longitude;

  /// Horizontal accuracy in meters, when the fix provides it.
  final double? accuracyMeters;

  /// Altitude in meters, when the fix provides it. Feeds T-403's
  /// elevation computation; null never blocks recording.
  final double? altitudeMeters;

  /// Fix time from the location provider (GPS time). May be out of order
  /// across callbacks, so it is diagnostic/carried data — never the
  /// ordering key. Kept (not collapsed into one timestamp) because the
  /// Spike's failure mode was using the callback timestamp AS the trace
  /// timestamp; both are stored so provider/callback skew stays visible.
  final DateTime providerTimestamp;

  /// Local device-clock time the recorder processed this fix. Monotonic
  /// within a run; the second half of the timing record.
  final DateTime observedAt;
  const RidePointRow({
    required this.rideId,
    required this.sequence,
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.altitudeMeters,
    required this.providerTimestamp,
    required this.observedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ride_id'] = Variable<String>(rideId);
    map['sequence'] = Variable<int>(sequence);
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    if (!nullToAbsent || accuracyMeters != null) {
      map['accuracy_meters'] = Variable<double>(accuracyMeters);
    }
    if (!nullToAbsent || altitudeMeters != null) {
      map['altitude_meters'] = Variable<double>(altitudeMeters);
    }
    map['provider_timestamp'] = Variable<DateTime>(providerTimestamp);
    map['observed_at'] = Variable<DateTime>(observedAt);
    return map;
  }

  RidePointsCompanion toCompanion(bool nullToAbsent) {
    return RidePointsCompanion(
      rideId: Value(rideId),
      sequence: Value(sequence),
      latitude: Value(latitude),
      longitude: Value(longitude),
      accuracyMeters: accuracyMeters == null && nullToAbsent
          ? const Value.absent()
          : Value(accuracyMeters),
      altitudeMeters: altitudeMeters == null && nullToAbsent
          ? const Value.absent()
          : Value(altitudeMeters),
      providerTimestamp: Value(providerTimestamp),
      observedAt: Value(observedAt),
    );
  }

  factory RidePointRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RidePointRow(
      rideId: serializer.fromJson<String>(json['rideId']),
      sequence: serializer.fromJson<int>(json['sequence']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      accuracyMeters: serializer.fromJson<double?>(json['accuracyMeters']),
      altitudeMeters: serializer.fromJson<double?>(json['altitudeMeters']),
      providerTimestamp: serializer.fromJson<DateTime>(
        json['providerTimestamp'],
      ),
      observedAt: serializer.fromJson<DateTime>(json['observedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'rideId': serializer.toJson<String>(rideId),
      'sequence': serializer.toJson<int>(sequence),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'accuracyMeters': serializer.toJson<double?>(accuracyMeters),
      'altitudeMeters': serializer.toJson<double?>(altitudeMeters),
      'providerTimestamp': serializer.toJson<DateTime>(providerTimestamp),
      'observedAt': serializer.toJson<DateTime>(observedAt),
    };
  }

  RidePointRow copyWith({
    String? rideId,
    int? sequence,
    double? latitude,
    double? longitude,
    Value<double?> accuracyMeters = const Value.absent(),
    Value<double?> altitudeMeters = const Value.absent(),
    DateTime? providerTimestamp,
    DateTime? observedAt,
  }) => RidePointRow(
    rideId: rideId ?? this.rideId,
    sequence: sequence ?? this.sequence,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    accuracyMeters: accuracyMeters.present
        ? accuracyMeters.value
        : this.accuracyMeters,
    altitudeMeters: altitudeMeters.present
        ? altitudeMeters.value
        : this.altitudeMeters,
    providerTimestamp: providerTimestamp ?? this.providerTimestamp,
    observedAt: observedAt ?? this.observedAt,
  );
  RidePointRow copyWithCompanion(RidePointsCompanion data) {
    return RidePointRow(
      rideId: data.rideId.present ? data.rideId.value : this.rideId,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      accuracyMeters: data.accuracyMeters.present
          ? data.accuracyMeters.value
          : this.accuracyMeters,
      altitudeMeters: data.altitudeMeters.present
          ? data.altitudeMeters.value
          : this.altitudeMeters,
      providerTimestamp: data.providerTimestamp.present
          ? data.providerTimestamp.value
          : this.providerTimestamp,
      observedAt: data.observedAt.present
          ? data.observedAt.value
          : this.observedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RidePointRow(')
          ..write('rideId: $rideId, ')
          ..write('sequence: $sequence, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('accuracyMeters: $accuracyMeters, ')
          ..write('altitudeMeters: $altitudeMeters, ')
          ..write('providerTimestamp: $providerTimestamp, ')
          ..write('observedAt: $observedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    rideId,
    sequence,
    latitude,
    longitude,
    accuracyMeters,
    altitudeMeters,
    providerTimestamp,
    observedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RidePointRow &&
          other.rideId == this.rideId &&
          other.sequence == this.sequence &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.accuracyMeters == this.accuracyMeters &&
          other.altitudeMeters == this.altitudeMeters &&
          other.providerTimestamp == this.providerTimestamp &&
          other.observedAt == this.observedAt);
}

class RidePointsCompanion extends UpdateCompanion<RidePointRow> {
  final Value<String> rideId;
  final Value<int> sequence;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<double?> accuracyMeters;
  final Value<double?> altitudeMeters;
  final Value<DateTime> providerTimestamp;
  final Value<DateTime> observedAt;
  final Value<int> rowid;
  const RidePointsCompanion({
    this.rideId = const Value.absent(),
    this.sequence = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.accuracyMeters = const Value.absent(),
    this.altitudeMeters = const Value.absent(),
    this.providerTimestamp = const Value.absent(),
    this.observedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RidePointsCompanion.insert({
    required String rideId,
    required int sequence,
    required double latitude,
    required double longitude,
    this.accuracyMeters = const Value.absent(),
    this.altitudeMeters = const Value.absent(),
    required DateTime providerTimestamp,
    required DateTime observedAt,
    this.rowid = const Value.absent(),
  }) : rideId = Value(rideId),
       sequence = Value(sequence),
       latitude = Value(latitude),
       longitude = Value(longitude),
       providerTimestamp = Value(providerTimestamp),
       observedAt = Value(observedAt);
  static Insertable<RidePointRow> custom({
    Expression<String>? rideId,
    Expression<int>? sequence,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<double>? accuracyMeters,
    Expression<double>? altitudeMeters,
    Expression<DateTime>? providerTimestamp,
    Expression<DateTime>? observedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (rideId != null) 'ride_id': rideId,
      if (sequence != null) 'sequence': sequence,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (accuracyMeters != null) 'accuracy_meters': accuracyMeters,
      if (altitudeMeters != null) 'altitude_meters': altitudeMeters,
      if (providerTimestamp != null) 'provider_timestamp': providerTimestamp,
      if (observedAt != null) 'observed_at': observedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RidePointsCompanion copyWith({
    Value<String>? rideId,
    Value<int>? sequence,
    Value<double>? latitude,
    Value<double>? longitude,
    Value<double?>? accuracyMeters,
    Value<double?>? altitudeMeters,
    Value<DateTime>? providerTimestamp,
    Value<DateTime>? observedAt,
    Value<int>? rowid,
  }) {
    return RidePointsCompanion(
      rideId: rideId ?? this.rideId,
      sequence: sequence ?? this.sequence,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      accuracyMeters: accuracyMeters ?? this.accuracyMeters,
      altitudeMeters: altitudeMeters ?? this.altitudeMeters,
      providerTimestamp: providerTimestamp ?? this.providerTimestamp,
      observedAt: observedAt ?? this.observedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (rideId.present) {
      map['ride_id'] = Variable<String>(rideId.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (accuracyMeters.present) {
      map['accuracy_meters'] = Variable<double>(accuracyMeters.value);
    }
    if (altitudeMeters.present) {
      map['altitude_meters'] = Variable<double>(altitudeMeters.value);
    }
    if (providerTimestamp.present) {
      map['provider_timestamp'] = Variable<DateTime>(providerTimestamp.value);
    }
    if (observedAt.present) {
      map['observed_at'] = Variable<DateTime>(observedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RidePointsCompanion(')
          ..write('rideId: $rideId, ')
          ..write('sequence: $sequence, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('accuracyMeters: $accuracyMeters, ')
          ..write('altitudeMeters: $altitudeMeters, ')
          ..write('providerTimestamp: $providerTimestamp, ')
          ..write('observedAt: $observedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReminderSettingsTable extends ReminderSettings
    with TableInfo<$ReminderSettingsTable, ReminderSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReminderSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownerUidMeta = const VerificationMeta(
    'ownerUid',
  );
  @override
  late final GeneratedColumn<String> ownerUid = GeneratedColumn<String>(
    'owner_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serviceEnabledMeta = const VerificationMeta(
    'serviceEnabled',
  );
  @override
  late final GeneratedColumn<bool> serviceEnabled = GeneratedColumn<bool>(
    'service_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("service_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _serviceLeadDaysMeta = const VerificationMeta(
    'serviceLeadDays',
  );
  @override
  late final GeneratedColumn<int> serviceLeadDays = GeneratedColumn<int>(
    'service_lead_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(7),
  );
  static const VerificationMeta _insuranceEnabledMeta = const VerificationMeta(
    'insuranceEnabled',
  );
  @override
  late final GeneratedColumn<bool> insuranceEnabled = GeneratedColumn<bool>(
    'insurance_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("insurance_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _insuranceLeadDaysMeta = const VerificationMeta(
    'insuranceLeadDays',
  );
  @override
  late final GeneratedColumn<int> insuranceLeadDays = GeneratedColumn<int>(
    'insurance_lead_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(30),
  );
  static const VerificationMeta _pucEnabledMeta = const VerificationMeta(
    'pucEnabled',
  );
  @override
  late final GeneratedColumn<bool> pucEnabled = GeneratedColumn<bool>(
    'puc_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("puc_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _pucLeadDaysMeta = const VerificationMeta(
    'pucLeadDays',
  );
  @override
  late final GeneratedColumn<int> pucLeadDays = GeneratedColumn<int>(
    'puc_lead_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(30),
  );
  static const VerificationMeta _coverageEnabledMeta = const VerificationMeta(
    'coverageEnabled',
  );
  @override
  late final GeneratedColumn<bool> coverageEnabled = GeneratedColumn<bool>(
    'coverage_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("coverage_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _coverageLeadDaysMeta = const VerificationMeta(
    'coverageLeadDays',
  );
  @override
  late final GeneratedColumn<int> coverageLeadDays = GeneratedColumn<int>(
    'coverage_lead_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    ownerUid,
    serviceEnabled,
    serviceLeadDays,
    insuranceEnabled,
    insuranceLeadDays,
    pucEnabled,
    pucLeadDays,
    coverageEnabled,
    coverageLeadDays,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reminder_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReminderSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owner_uid')) {
      context.handle(
        _ownerUidMeta,
        ownerUid.isAcceptableOrUnknown(data['owner_uid']!, _ownerUidMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerUidMeta);
    }
    if (data.containsKey('service_enabled')) {
      context.handle(
        _serviceEnabledMeta,
        serviceEnabled.isAcceptableOrUnknown(
          data['service_enabled']!,
          _serviceEnabledMeta,
        ),
      );
    }
    if (data.containsKey('service_lead_days')) {
      context.handle(
        _serviceLeadDaysMeta,
        serviceLeadDays.isAcceptableOrUnknown(
          data['service_lead_days']!,
          _serviceLeadDaysMeta,
        ),
      );
    }
    if (data.containsKey('insurance_enabled')) {
      context.handle(
        _insuranceEnabledMeta,
        insuranceEnabled.isAcceptableOrUnknown(
          data['insurance_enabled']!,
          _insuranceEnabledMeta,
        ),
      );
    }
    if (data.containsKey('insurance_lead_days')) {
      context.handle(
        _insuranceLeadDaysMeta,
        insuranceLeadDays.isAcceptableOrUnknown(
          data['insurance_lead_days']!,
          _insuranceLeadDaysMeta,
        ),
      );
    }
    if (data.containsKey('puc_enabled')) {
      context.handle(
        _pucEnabledMeta,
        pucEnabled.isAcceptableOrUnknown(data['puc_enabled']!, _pucEnabledMeta),
      );
    }
    if (data.containsKey('puc_lead_days')) {
      context.handle(
        _pucLeadDaysMeta,
        pucLeadDays.isAcceptableOrUnknown(
          data['puc_lead_days']!,
          _pucLeadDaysMeta,
        ),
      );
    }
    if (data.containsKey('coverage_enabled')) {
      context.handle(
        _coverageEnabledMeta,
        coverageEnabled.isAcceptableOrUnknown(
          data['coverage_enabled']!,
          _coverageEnabledMeta,
        ),
      );
    }
    if (data.containsKey('coverage_lead_days')) {
      context.handle(
        _coverageLeadDaysMeta,
        coverageLeadDays.isAcceptableOrUnknown(
          data['coverage_lead_days']!,
          _coverageLeadDaysMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ownerUid};
  @override
  ReminderSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReminderSetting(
      ownerUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_uid'],
      )!,
      serviceEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}service_enabled'],
      )!,
      serviceLeadDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}service_lead_days'],
      )!,
      insuranceEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}insurance_enabled'],
      )!,
      insuranceLeadDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}insurance_lead_days'],
      )!,
      pucEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}puc_enabled'],
      )!,
      pucLeadDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}puc_lead_days'],
      )!,
      coverageEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}coverage_enabled'],
      )!,
      coverageLeadDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}coverage_lead_days'],
      )!,
    );
  }

  @override
  $ReminderSettingsTable createAlias(String alias) {
    return $ReminderSettingsTable(attachedDatabase, alias);
  }
}

class ReminderSetting extends DataClass implements Insertable<ReminderSetting> {
  final String ownerUid;
  final bool serviceEnabled;
  final int serviceLeadDays;
  final bool insuranceEnabled;
  final int insuranceLeadDays;
  final bool pucEnabled;
  final int pucLeadDays;
  final bool coverageEnabled;
  final int coverageLeadDays;
  const ReminderSetting({
    required this.ownerUid,
    required this.serviceEnabled,
    required this.serviceLeadDays,
    required this.insuranceEnabled,
    required this.insuranceLeadDays,
    required this.pucEnabled,
    required this.pucLeadDays,
    required this.coverageEnabled,
    required this.coverageLeadDays,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owner_uid'] = Variable<String>(ownerUid);
    map['service_enabled'] = Variable<bool>(serviceEnabled);
    map['service_lead_days'] = Variable<int>(serviceLeadDays);
    map['insurance_enabled'] = Variable<bool>(insuranceEnabled);
    map['insurance_lead_days'] = Variable<int>(insuranceLeadDays);
    map['puc_enabled'] = Variable<bool>(pucEnabled);
    map['puc_lead_days'] = Variable<int>(pucLeadDays);
    map['coverage_enabled'] = Variable<bool>(coverageEnabled);
    map['coverage_lead_days'] = Variable<int>(coverageLeadDays);
    return map;
  }

  ReminderSettingsCompanion toCompanion(bool nullToAbsent) {
    return ReminderSettingsCompanion(
      ownerUid: Value(ownerUid),
      serviceEnabled: Value(serviceEnabled),
      serviceLeadDays: Value(serviceLeadDays),
      insuranceEnabled: Value(insuranceEnabled),
      insuranceLeadDays: Value(insuranceLeadDays),
      pucEnabled: Value(pucEnabled),
      pucLeadDays: Value(pucLeadDays),
      coverageEnabled: Value(coverageEnabled),
      coverageLeadDays: Value(coverageLeadDays),
    );
  }

  factory ReminderSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReminderSetting(
      ownerUid: serializer.fromJson<String>(json['ownerUid']),
      serviceEnabled: serializer.fromJson<bool>(json['serviceEnabled']),
      serviceLeadDays: serializer.fromJson<int>(json['serviceLeadDays']),
      insuranceEnabled: serializer.fromJson<bool>(json['insuranceEnabled']),
      insuranceLeadDays: serializer.fromJson<int>(json['insuranceLeadDays']),
      pucEnabled: serializer.fromJson<bool>(json['pucEnabled']),
      pucLeadDays: serializer.fromJson<int>(json['pucLeadDays']),
      coverageEnabled: serializer.fromJson<bool>(json['coverageEnabled']),
      coverageLeadDays: serializer.fromJson<int>(json['coverageLeadDays']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownerUid': serializer.toJson<String>(ownerUid),
      'serviceEnabled': serializer.toJson<bool>(serviceEnabled),
      'serviceLeadDays': serializer.toJson<int>(serviceLeadDays),
      'insuranceEnabled': serializer.toJson<bool>(insuranceEnabled),
      'insuranceLeadDays': serializer.toJson<int>(insuranceLeadDays),
      'pucEnabled': serializer.toJson<bool>(pucEnabled),
      'pucLeadDays': serializer.toJson<int>(pucLeadDays),
      'coverageEnabled': serializer.toJson<bool>(coverageEnabled),
      'coverageLeadDays': serializer.toJson<int>(coverageLeadDays),
    };
  }

  ReminderSetting copyWith({
    String? ownerUid,
    bool? serviceEnabled,
    int? serviceLeadDays,
    bool? insuranceEnabled,
    int? insuranceLeadDays,
    bool? pucEnabled,
    int? pucLeadDays,
    bool? coverageEnabled,
    int? coverageLeadDays,
  }) => ReminderSetting(
    ownerUid: ownerUid ?? this.ownerUid,
    serviceEnabled: serviceEnabled ?? this.serviceEnabled,
    serviceLeadDays: serviceLeadDays ?? this.serviceLeadDays,
    insuranceEnabled: insuranceEnabled ?? this.insuranceEnabled,
    insuranceLeadDays: insuranceLeadDays ?? this.insuranceLeadDays,
    pucEnabled: pucEnabled ?? this.pucEnabled,
    pucLeadDays: pucLeadDays ?? this.pucLeadDays,
    coverageEnabled: coverageEnabled ?? this.coverageEnabled,
    coverageLeadDays: coverageLeadDays ?? this.coverageLeadDays,
  );
  ReminderSetting copyWithCompanion(ReminderSettingsCompanion data) {
    return ReminderSetting(
      ownerUid: data.ownerUid.present ? data.ownerUid.value : this.ownerUid,
      serviceEnabled: data.serviceEnabled.present
          ? data.serviceEnabled.value
          : this.serviceEnabled,
      serviceLeadDays: data.serviceLeadDays.present
          ? data.serviceLeadDays.value
          : this.serviceLeadDays,
      insuranceEnabled: data.insuranceEnabled.present
          ? data.insuranceEnabled.value
          : this.insuranceEnabled,
      insuranceLeadDays: data.insuranceLeadDays.present
          ? data.insuranceLeadDays.value
          : this.insuranceLeadDays,
      pucEnabled: data.pucEnabled.present
          ? data.pucEnabled.value
          : this.pucEnabled,
      pucLeadDays: data.pucLeadDays.present
          ? data.pucLeadDays.value
          : this.pucLeadDays,
      coverageEnabled: data.coverageEnabled.present
          ? data.coverageEnabled.value
          : this.coverageEnabled,
      coverageLeadDays: data.coverageLeadDays.present
          ? data.coverageLeadDays.value
          : this.coverageLeadDays,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReminderSetting(')
          ..write('ownerUid: $ownerUid, ')
          ..write('serviceEnabled: $serviceEnabled, ')
          ..write('serviceLeadDays: $serviceLeadDays, ')
          ..write('insuranceEnabled: $insuranceEnabled, ')
          ..write('insuranceLeadDays: $insuranceLeadDays, ')
          ..write('pucEnabled: $pucEnabled, ')
          ..write('pucLeadDays: $pucLeadDays, ')
          ..write('coverageEnabled: $coverageEnabled, ')
          ..write('coverageLeadDays: $coverageLeadDays')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ownerUid,
    serviceEnabled,
    serviceLeadDays,
    insuranceEnabled,
    insuranceLeadDays,
    pucEnabled,
    pucLeadDays,
    coverageEnabled,
    coverageLeadDays,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReminderSetting &&
          other.ownerUid == this.ownerUid &&
          other.serviceEnabled == this.serviceEnabled &&
          other.serviceLeadDays == this.serviceLeadDays &&
          other.insuranceEnabled == this.insuranceEnabled &&
          other.insuranceLeadDays == this.insuranceLeadDays &&
          other.pucEnabled == this.pucEnabled &&
          other.pucLeadDays == this.pucLeadDays &&
          other.coverageEnabled == this.coverageEnabled &&
          other.coverageLeadDays == this.coverageLeadDays);
}

class ReminderSettingsCompanion extends UpdateCompanion<ReminderSetting> {
  final Value<String> ownerUid;
  final Value<bool> serviceEnabled;
  final Value<int> serviceLeadDays;
  final Value<bool> insuranceEnabled;
  final Value<int> insuranceLeadDays;
  final Value<bool> pucEnabled;
  final Value<int> pucLeadDays;
  final Value<bool> coverageEnabled;
  final Value<int> coverageLeadDays;
  final Value<int> rowid;
  const ReminderSettingsCompanion({
    this.ownerUid = const Value.absent(),
    this.serviceEnabled = const Value.absent(),
    this.serviceLeadDays = const Value.absent(),
    this.insuranceEnabled = const Value.absent(),
    this.insuranceLeadDays = const Value.absent(),
    this.pucEnabled = const Value.absent(),
    this.pucLeadDays = const Value.absent(),
    this.coverageEnabled = const Value.absent(),
    this.coverageLeadDays = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReminderSettingsCompanion.insert({
    required String ownerUid,
    this.serviceEnabled = const Value.absent(),
    this.serviceLeadDays = const Value.absent(),
    this.insuranceEnabled = const Value.absent(),
    this.insuranceLeadDays = const Value.absent(),
    this.pucEnabled = const Value.absent(),
    this.pucLeadDays = const Value.absent(),
    this.coverageEnabled = const Value.absent(),
    this.coverageLeadDays = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : ownerUid = Value(ownerUid);
  static Insertable<ReminderSetting> custom({
    Expression<String>? ownerUid,
    Expression<bool>? serviceEnabled,
    Expression<int>? serviceLeadDays,
    Expression<bool>? insuranceEnabled,
    Expression<int>? insuranceLeadDays,
    Expression<bool>? pucEnabled,
    Expression<int>? pucLeadDays,
    Expression<bool>? coverageEnabled,
    Expression<int>? coverageLeadDays,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownerUid != null) 'owner_uid': ownerUid,
      if (serviceEnabled != null) 'service_enabled': serviceEnabled,
      if (serviceLeadDays != null) 'service_lead_days': serviceLeadDays,
      if (insuranceEnabled != null) 'insurance_enabled': insuranceEnabled,
      if (insuranceLeadDays != null) 'insurance_lead_days': insuranceLeadDays,
      if (pucEnabled != null) 'puc_enabled': pucEnabled,
      if (pucLeadDays != null) 'puc_lead_days': pucLeadDays,
      if (coverageEnabled != null) 'coverage_enabled': coverageEnabled,
      if (coverageLeadDays != null) 'coverage_lead_days': coverageLeadDays,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReminderSettingsCompanion copyWith({
    Value<String>? ownerUid,
    Value<bool>? serviceEnabled,
    Value<int>? serviceLeadDays,
    Value<bool>? insuranceEnabled,
    Value<int>? insuranceLeadDays,
    Value<bool>? pucEnabled,
    Value<int>? pucLeadDays,
    Value<bool>? coverageEnabled,
    Value<int>? coverageLeadDays,
    Value<int>? rowid,
  }) {
    return ReminderSettingsCompanion(
      ownerUid: ownerUid ?? this.ownerUid,
      serviceEnabled: serviceEnabled ?? this.serviceEnabled,
      serviceLeadDays: serviceLeadDays ?? this.serviceLeadDays,
      insuranceEnabled: insuranceEnabled ?? this.insuranceEnabled,
      insuranceLeadDays: insuranceLeadDays ?? this.insuranceLeadDays,
      pucEnabled: pucEnabled ?? this.pucEnabled,
      pucLeadDays: pucLeadDays ?? this.pucLeadDays,
      coverageEnabled: coverageEnabled ?? this.coverageEnabled,
      coverageLeadDays: coverageLeadDays ?? this.coverageLeadDays,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownerUid.present) {
      map['owner_uid'] = Variable<String>(ownerUid.value);
    }
    if (serviceEnabled.present) {
      map['service_enabled'] = Variable<bool>(serviceEnabled.value);
    }
    if (serviceLeadDays.present) {
      map['service_lead_days'] = Variable<int>(serviceLeadDays.value);
    }
    if (insuranceEnabled.present) {
      map['insurance_enabled'] = Variable<bool>(insuranceEnabled.value);
    }
    if (insuranceLeadDays.present) {
      map['insurance_lead_days'] = Variable<int>(insuranceLeadDays.value);
    }
    if (pucEnabled.present) {
      map['puc_enabled'] = Variable<bool>(pucEnabled.value);
    }
    if (pucLeadDays.present) {
      map['puc_lead_days'] = Variable<int>(pucLeadDays.value);
    }
    if (coverageEnabled.present) {
      map['coverage_enabled'] = Variable<bool>(coverageEnabled.value);
    }
    if (coverageLeadDays.present) {
      map['coverage_lead_days'] = Variable<int>(coverageLeadDays.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReminderSettingsCompanion(')
          ..write('ownerUid: $ownerUid, ')
          ..write('serviceEnabled: $serviceEnabled, ')
          ..write('serviceLeadDays: $serviceLeadDays, ')
          ..write('insuranceEnabled: $insuranceEnabled, ')
          ..write('insuranceLeadDays: $insuranceLeadDays, ')
          ..write('pucEnabled: $pucEnabled, ')
          ..write('pucLeadDays: $pucLeadDays, ')
          ..write('coverageEnabled: $coverageEnabled, ')
          ..write('coverageLeadDays: $coverageLeadDays, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReminderScheduledTable extends ReminderScheduled
    with TableInfo<$ReminderScheduledTable, ScheduledReminderRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReminderScheduledTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerUidMeta = const VerificationMeta(
    'ownerUid',
  );
  @override
  late final GeneratedColumn<String> ownerUid = GeneratedColumn<String>(
    'owner_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fireAtMillisMeta = const VerificationMeta(
    'fireAtMillis',
  );
  @override
  late final GeneratedColumn<int> fireAtMillis = GeneratedColumn<int>(
    'fire_at_millis',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerUid,
    category,
    fireAtMillis,
    title,
    body,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reminder_scheduled';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScheduledReminderRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_uid')) {
      context.handle(
        _ownerUidMeta,
        ownerUid.isAcceptableOrUnknown(data['owner_uid']!, _ownerUidMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerUidMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('fire_at_millis')) {
      context.handle(
        _fireAtMillisMeta,
        fireAtMillis.isAcceptableOrUnknown(
          data['fire_at_millis']!,
          _fireAtMillisMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fireAtMillisMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScheduledReminderRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScheduledReminderRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_uid'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      fireAtMillis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fire_at_millis'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
    );
  }

  @override
  $ReminderScheduledTable createAlias(String alias) {
    return $ReminderScheduledTable(attachedDatabase, alias);
  }
}

class ScheduledReminderRow extends DataClass
    implements Insertable<ScheduledReminderRow> {
  /// Deterministic id (`svc|doc|cov:...`, see reminder IDs).
  final String id;
  final String ownerUid;
  final String category;
  final int fireAtMillis;
  final String title;
  final String body;
  const ScheduledReminderRow({
    required this.id,
    required this.ownerUid,
    required this.category,
    required this.fireAtMillis,
    required this.title,
    required this.body,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_uid'] = Variable<String>(ownerUid);
    map['category'] = Variable<String>(category);
    map['fire_at_millis'] = Variable<int>(fireAtMillis);
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    return map;
  }

  ReminderScheduledCompanion toCompanion(bool nullToAbsent) {
    return ReminderScheduledCompanion(
      id: Value(id),
      ownerUid: Value(ownerUid),
      category: Value(category),
      fireAtMillis: Value(fireAtMillis),
      title: Value(title),
      body: Value(body),
    );
  }

  factory ScheduledReminderRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScheduledReminderRow(
      id: serializer.fromJson<String>(json['id']),
      ownerUid: serializer.fromJson<String>(json['ownerUid']),
      category: serializer.fromJson<String>(json['category']),
      fireAtMillis: serializer.fromJson<int>(json['fireAtMillis']),
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'ownerUid': serializer.toJson<String>(ownerUid),
      'category': serializer.toJson<String>(category),
      'fireAtMillis': serializer.toJson<int>(fireAtMillis),
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
    };
  }

  ScheduledReminderRow copyWith({
    String? id,
    String? ownerUid,
    String? category,
    int? fireAtMillis,
    String? title,
    String? body,
  }) => ScheduledReminderRow(
    id: id ?? this.id,
    ownerUid: ownerUid ?? this.ownerUid,
    category: category ?? this.category,
    fireAtMillis: fireAtMillis ?? this.fireAtMillis,
    title: title ?? this.title,
    body: body ?? this.body,
  );
  ScheduledReminderRow copyWithCompanion(ReminderScheduledCompanion data) {
    return ScheduledReminderRow(
      id: data.id.present ? data.id.value : this.id,
      ownerUid: data.ownerUid.present ? data.ownerUid.value : this.ownerUid,
      category: data.category.present ? data.category.value : this.category,
      fireAtMillis: data.fireAtMillis.present
          ? data.fireAtMillis.value
          : this.fireAtMillis,
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScheduledReminderRow(')
          ..write('id: $id, ')
          ..write('ownerUid: $ownerUid, ')
          ..write('category: $category, ')
          ..write('fireAtMillis: $fireAtMillis, ')
          ..write('title: $title, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, ownerUid, category, fireAtMillis, title, body);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScheduledReminderRow &&
          other.id == this.id &&
          other.ownerUid == this.ownerUid &&
          other.category == this.category &&
          other.fireAtMillis == this.fireAtMillis &&
          other.title == this.title &&
          other.body == this.body);
}

class ReminderScheduledCompanion extends UpdateCompanion<ScheduledReminderRow> {
  final Value<String> id;
  final Value<String> ownerUid;
  final Value<String> category;
  final Value<int> fireAtMillis;
  final Value<String> title;
  final Value<String> body;
  final Value<int> rowid;
  const ReminderScheduledCompanion({
    this.id = const Value.absent(),
    this.ownerUid = const Value.absent(),
    this.category = const Value.absent(),
    this.fireAtMillis = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReminderScheduledCompanion.insert({
    required String id,
    required String ownerUid,
    required String category,
    required int fireAtMillis,
    required String title,
    required String body,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerUid = Value(ownerUid),
       category = Value(category),
       fireAtMillis = Value(fireAtMillis),
       title = Value(title),
       body = Value(body);
  static Insertable<ScheduledReminderRow> custom({
    Expression<String>? id,
    Expression<String>? ownerUid,
    Expression<String>? category,
    Expression<int>? fireAtMillis,
    Expression<String>? title,
    Expression<String>? body,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerUid != null) 'owner_uid': ownerUid,
      if (category != null) 'category': category,
      if (fireAtMillis != null) 'fire_at_millis': fireAtMillis,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReminderScheduledCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerUid,
    Value<String>? category,
    Value<int>? fireAtMillis,
    Value<String>? title,
    Value<String>? body,
    Value<int>? rowid,
  }) {
    return ReminderScheduledCompanion(
      id: id ?? this.id,
      ownerUid: ownerUid ?? this.ownerUid,
      category: category ?? this.category,
      fireAtMillis: fireAtMillis ?? this.fireAtMillis,
      title: title ?? this.title,
      body: body ?? this.body,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerUid.present) {
      map['owner_uid'] = Variable<String>(ownerUid.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (fireAtMillis.present) {
      map['fire_at_millis'] = Variable<int>(fireAtMillis.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReminderScheduledCompanion(')
          ..write('id: $id, ')
          ..write('ownerUid: $ownerUid, ')
          ..write('category: $category, ')
          ..write('fireAtMillis: $fireAtMillis, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReminderDeliveriesTable extends ReminderDeliveries
    with TableInfo<$ReminderDeliveriesTable, ReminderDeliveryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReminderDeliveriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _firedAtMillisMeta = const VerificationMeta(
    'firedAtMillis',
  );
  @override
  late final GeneratedColumn<int> firedAtMillis = GeneratedColumn<int>(
    'fired_at_millis',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, firedAtMillis];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reminder_deliveries';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReminderDeliveryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('fired_at_millis')) {
      context.handle(
        _firedAtMillisMeta,
        firedAtMillis.isAcceptableOrUnknown(
          data['fired_at_millis']!,
          _firedAtMillisMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_firedAtMillisMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReminderDeliveryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReminderDeliveryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      firedAtMillis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fired_at_millis'],
      )!,
    );
  }

  @override
  $ReminderDeliveriesTable createAlias(String alias) {
    return $ReminderDeliveriesTable(attachedDatabase, alias);
  }
}

class ReminderDeliveryRow extends DataClass
    implements Insertable<ReminderDeliveryRow> {
  final String id;
  final int firedAtMillis;
  const ReminderDeliveryRow({required this.id, required this.firedAtMillis});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['fired_at_millis'] = Variable<int>(firedAtMillis);
    return map;
  }

  ReminderDeliveriesCompanion toCompanion(bool nullToAbsent) {
    return ReminderDeliveriesCompanion(
      id: Value(id),
      firedAtMillis: Value(firedAtMillis),
    );
  }

  factory ReminderDeliveryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReminderDeliveryRow(
      id: serializer.fromJson<String>(json['id']),
      firedAtMillis: serializer.fromJson<int>(json['firedAtMillis']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'firedAtMillis': serializer.toJson<int>(firedAtMillis),
    };
  }

  ReminderDeliveryRow copyWith({String? id, int? firedAtMillis}) =>
      ReminderDeliveryRow(
        id: id ?? this.id,
        firedAtMillis: firedAtMillis ?? this.firedAtMillis,
      );
  ReminderDeliveryRow copyWithCompanion(ReminderDeliveriesCompanion data) {
    return ReminderDeliveryRow(
      id: data.id.present ? data.id.value : this.id,
      firedAtMillis: data.firedAtMillis.present
          ? data.firedAtMillis.value
          : this.firedAtMillis,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReminderDeliveryRow(')
          ..write('id: $id, ')
          ..write('firedAtMillis: $firedAtMillis')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, firedAtMillis);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReminderDeliveryRow &&
          other.id == this.id &&
          other.firedAtMillis == this.firedAtMillis);
}

class ReminderDeliveriesCompanion extends UpdateCompanion<ReminderDeliveryRow> {
  final Value<String> id;
  final Value<int> firedAtMillis;
  final Value<int> rowid;
  const ReminderDeliveriesCompanion({
    this.id = const Value.absent(),
    this.firedAtMillis = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReminderDeliveriesCompanion.insert({
    required String id,
    required int firedAtMillis,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       firedAtMillis = Value(firedAtMillis);
  static Insertable<ReminderDeliveryRow> custom({
    Expression<String>? id,
    Expression<int>? firedAtMillis,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (firedAtMillis != null) 'fired_at_millis': firedAtMillis,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReminderDeliveriesCompanion copyWith({
    Value<String>? id,
    Value<int>? firedAtMillis,
    Value<int>? rowid,
  }) {
    return ReminderDeliveriesCompanion(
      id: id ?? this.id,
      firedAtMillis: firedAtMillis ?? this.firedAtMillis,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (firedAtMillis.present) {
      map['fired_at_millis'] = Variable<int>(firedAtMillis.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReminderDeliveriesCompanion(')
          ..write('id: $id, ')
          ..write('firedAtMillis: $firedAtMillis, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $VehiclesTable vehicles = $VehiclesTable(this);
  late final $ServiceIntervalRulesTable serviceIntervalRules =
      $ServiceIntervalRulesTable(this);
  late final $WarrantyRulesTable warrantyRules = $WarrantyRulesTable(this);
  late final $UnresolvedBikeCapturesTable unresolvedBikeCaptures =
      $UnresolvedBikeCapturesTable(this);
  late final $FillUpsTable fillUps = $FillUpsTable(this);
  late final $SyncQueueEntriesTable syncQueueEntries = $SyncQueueEntriesTable(
    this,
  );
  late final $RiderMetricsTable riderMetrics = $RiderMetricsTable(this);
  late final $SyncWatermarksTable syncWatermarks = $SyncWatermarksTable(this);
  late final $SyncConflictsTable syncConflicts = $SyncConflictsTable(this);
  late final $ServiceRecordsTable serviceRecords = $ServiceRecordsTable(this);
  late final $RiderDocumentsTable riderDocuments = $RiderDocumentsTable(this);
  late final $RidesTable rides = $RidesTable(this);
  late final $RidePointsTable ridePoints = $RidePointsTable(this);
  late final $ReminderSettingsTable reminderSettings = $ReminderSettingsTable(
    this,
  );
  late final $ReminderScheduledTable reminderScheduled =
      $ReminderScheduledTable(this);
  late final $ReminderDeliveriesTable reminderDeliveries =
      $ReminderDeliveriesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    vehicles,
    serviceIntervalRules,
    warrantyRules,
    unresolvedBikeCaptures,
    fillUps,
    syncQueueEntries,
    riderMetrics,
    syncWatermarks,
    syncConflicts,
    serviceRecords,
    riderDocuments,
    rides,
    ridePoints,
    reminderSettings,
    reminderScheduled,
    reminderDeliveries,
  ];
}

typedef $$VehiclesTableCreateCompanionBuilder =
    VehiclesCompanion Function({
      required String vehicleId,
      required String brand,
      required String model,
      Value<String?> variant,
      required String category,
      required double engineDisplacement,
      required String fuelType,
      required String emissionStandard,
      required String buildType,
      Value<String?> buildTypeSourceText,
      required String generation,
      required int productionFrom,
      Value<int?> productionTo,
      required String market,
      required String status,
      Value<String?> manufacturerModelCode,
      required String verificationStatus,
      required Map<String, dynamic> source,
      required String lastVerified,
      Value<int> rowid,
    });
typedef $$VehiclesTableUpdateCompanionBuilder =
    VehiclesCompanion Function({
      Value<String> vehicleId,
      Value<String> brand,
      Value<String> model,
      Value<String?> variant,
      Value<String> category,
      Value<double> engineDisplacement,
      Value<String> fuelType,
      Value<String> emissionStandard,
      Value<String> buildType,
      Value<String?> buildTypeSourceText,
      Value<String> generation,
      Value<int> productionFrom,
      Value<int?> productionTo,
      Value<String> market,
      Value<String> status,
      Value<String?> manufacturerModelCode,
      Value<String> verificationStatus,
      Value<Map<String, dynamic>> source,
      Value<String> lastVerified,
      Value<int> rowid,
    });

class $$VehiclesTableFilterComposer
    extends Composer<_$AppDatabase, $VehiclesTable> {
  $$VehiclesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get vehicleId => $composableBuilder(
    column: $table.vehicleId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get brand => $composableBuilder(
    column: $table.brand,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variant => $composableBuilder(
    column: $table.variant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get engineDisplacement => $composableBuilder(
    column: $table.engineDisplacement,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fuelType => $composableBuilder(
    column: $table.fuelType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get emissionStandard => $composableBuilder(
    column: $table.emissionStandard,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get buildType => $composableBuilder(
    column: $table.buildType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get buildTypeSourceText => $composableBuilder(
    column: $table.buildTypeSourceText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get productionFrom => $composableBuilder(
    column: $table.productionFrom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get productionTo => $composableBuilder(
    column: $table.productionTo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get market => $composableBuilder(
    column: $table.market,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get manufacturerModelCode => $composableBuilder(
    column: $table.manufacturerModelCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get verificationStatus => $composableBuilder(
    column: $table.verificationStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    Map<String, dynamic>,
    Map<String, dynamic>,
    String
  >
  get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get lastVerified => $composableBuilder(
    column: $table.lastVerified,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VehiclesTableOrderingComposer
    extends Composer<_$AppDatabase, $VehiclesTable> {
  $$VehiclesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get vehicleId => $composableBuilder(
    column: $table.vehicleId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get brand => $composableBuilder(
    column: $table.brand,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variant => $composableBuilder(
    column: $table.variant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get engineDisplacement => $composableBuilder(
    column: $table.engineDisplacement,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fuelType => $composableBuilder(
    column: $table.fuelType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get emissionStandard => $composableBuilder(
    column: $table.emissionStandard,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get buildType => $composableBuilder(
    column: $table.buildType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get buildTypeSourceText => $composableBuilder(
    column: $table.buildTypeSourceText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get productionFrom => $composableBuilder(
    column: $table.productionFrom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get productionTo => $composableBuilder(
    column: $table.productionTo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get market => $composableBuilder(
    column: $table.market,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get manufacturerModelCode => $composableBuilder(
    column: $table.manufacturerModelCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get verificationStatus => $composableBuilder(
    column: $table.verificationStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastVerified => $composableBuilder(
    column: $table.lastVerified,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VehiclesTableAnnotationComposer
    extends Composer<_$AppDatabase, $VehiclesTable> {
  $$VehiclesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get vehicleId =>
      $composableBuilder(column: $table.vehicleId, builder: (column) => column);

  GeneratedColumn<String> get brand =>
      $composableBuilder(column: $table.brand, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<String> get variant =>
      $composableBuilder(column: $table.variant, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<double> get engineDisplacement => $composableBuilder(
    column: $table.engineDisplacement,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fuelType =>
      $composableBuilder(column: $table.fuelType, builder: (column) => column);

  GeneratedColumn<String> get emissionStandard => $composableBuilder(
    column: $table.emissionStandard,
    builder: (column) => column,
  );

  GeneratedColumn<String> get buildType =>
      $composableBuilder(column: $table.buildType, builder: (column) => column);

  GeneratedColumn<String> get buildTypeSourceText => $composableBuilder(
    column: $table.buildTypeSourceText,
    builder: (column) => column,
  );

  GeneratedColumn<String> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => column,
  );

  GeneratedColumn<int> get productionFrom => $composableBuilder(
    column: $table.productionFrom,
    builder: (column) => column,
  );

  GeneratedColumn<int> get productionTo => $composableBuilder(
    column: $table.productionTo,
    builder: (column) => column,
  );

  GeneratedColumn<String> get market =>
      $composableBuilder(column: $table.market, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get manufacturerModelCode => $composableBuilder(
    column: $table.manufacturerModelCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get verificationStatus => $composableBuilder(
    column: $table.verificationStatus,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<Map<String, dynamic>, String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get lastVerified => $composableBuilder(
    column: $table.lastVerified,
    builder: (column) => column,
  );
}

class $$VehiclesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $VehiclesTable,
          VehicleRow,
          $$VehiclesTableFilterComposer,
          $$VehiclesTableOrderingComposer,
          $$VehiclesTableAnnotationComposer,
          $$VehiclesTableCreateCompanionBuilder,
          $$VehiclesTableUpdateCompanionBuilder,
          (
            VehicleRow,
            BaseReferences<_$AppDatabase, $VehiclesTable, VehicleRow>,
          ),
          VehicleRow,
          PrefetchHooks Function()
        > {
  $$VehiclesTableTableManager(_$AppDatabase db, $VehiclesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VehiclesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VehiclesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VehiclesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> vehicleId = const Value.absent(),
                Value<String> brand = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<String?> variant = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<double> engineDisplacement = const Value.absent(),
                Value<String> fuelType = const Value.absent(),
                Value<String> emissionStandard = const Value.absent(),
                Value<String> buildType = const Value.absent(),
                Value<String?> buildTypeSourceText = const Value.absent(),
                Value<String> generation = const Value.absent(),
                Value<int> productionFrom = const Value.absent(),
                Value<int?> productionTo = const Value.absent(),
                Value<String> market = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> manufacturerModelCode = const Value.absent(),
                Value<String> verificationStatus = const Value.absent(),
                Value<Map<String, dynamic>> source = const Value.absent(),
                Value<String> lastVerified = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VehiclesCompanion(
                vehicleId: vehicleId,
                brand: brand,
                model: model,
                variant: variant,
                category: category,
                engineDisplacement: engineDisplacement,
                fuelType: fuelType,
                emissionStandard: emissionStandard,
                buildType: buildType,
                buildTypeSourceText: buildTypeSourceText,
                generation: generation,
                productionFrom: productionFrom,
                productionTo: productionTo,
                market: market,
                status: status,
                manufacturerModelCode: manufacturerModelCode,
                verificationStatus: verificationStatus,
                source: source,
                lastVerified: lastVerified,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String vehicleId,
                required String brand,
                required String model,
                Value<String?> variant = const Value.absent(),
                required String category,
                required double engineDisplacement,
                required String fuelType,
                required String emissionStandard,
                required String buildType,
                Value<String?> buildTypeSourceText = const Value.absent(),
                required String generation,
                required int productionFrom,
                Value<int?> productionTo = const Value.absent(),
                required String market,
                required String status,
                Value<String?> manufacturerModelCode = const Value.absent(),
                required String verificationStatus,
                required Map<String, dynamic> source,
                required String lastVerified,
                Value<int> rowid = const Value.absent(),
              }) => VehiclesCompanion.insert(
                vehicleId: vehicleId,
                brand: brand,
                model: model,
                variant: variant,
                category: category,
                engineDisplacement: engineDisplacement,
                fuelType: fuelType,
                emissionStandard: emissionStandard,
                buildType: buildType,
                buildTypeSourceText: buildTypeSourceText,
                generation: generation,
                productionFrom: productionFrom,
                productionTo: productionTo,
                market: market,
                status: status,
                manufacturerModelCode: manufacturerModelCode,
                verificationStatus: verificationStatus,
                source: source,
                lastVerified: lastVerified,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VehiclesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $VehiclesTable,
      VehicleRow,
      $$VehiclesTableFilterComposer,
      $$VehiclesTableOrderingComposer,
      $$VehiclesTableAnnotationComposer,
      $$VehiclesTableCreateCompanionBuilder,
      $$VehiclesTableUpdateCompanionBuilder,
      (VehicleRow, BaseReferences<_$AppDatabase, $VehiclesTable, VehicleRow>),
      VehicleRow,
      PrefetchHooks Function()
    >;
typedef $$ServiceIntervalRulesTableCreateCompanionBuilder =
    ServiceIntervalRulesCompanion Function({
      required String vehicleId,
      required String costTier,
      required List<dynamic> serviceSchedule,
      required Map<String, dynamic> source,
      required String lastVerified,
      Value<int> rowid,
    });
typedef $$ServiceIntervalRulesTableUpdateCompanionBuilder =
    ServiceIntervalRulesCompanion Function({
      Value<String> vehicleId,
      Value<String> costTier,
      Value<List<dynamic>> serviceSchedule,
      Value<Map<String, dynamic>> source,
      Value<String> lastVerified,
      Value<int> rowid,
    });

class $$ServiceIntervalRulesTableFilterComposer
    extends Composer<_$AppDatabase, $ServiceIntervalRulesTable> {
  $$ServiceIntervalRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get vehicleId => $composableBuilder(
    column: $table.vehicleId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get costTier => $composableBuilder(
    column: $table.costTier,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<dynamic>, List<dynamic>, String>
  get serviceSchedule => $composableBuilder(
    column: $table.serviceSchedule,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<
    Map<String, dynamic>,
    Map<String, dynamic>,
    String
  >
  get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get lastVerified => $composableBuilder(
    column: $table.lastVerified,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ServiceIntervalRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $ServiceIntervalRulesTable> {
  $$ServiceIntervalRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get vehicleId => $composableBuilder(
    column: $table.vehicleId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get costTier => $composableBuilder(
    column: $table.costTier,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serviceSchedule => $composableBuilder(
    column: $table.serviceSchedule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastVerified => $composableBuilder(
    column: $table.lastVerified,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ServiceIntervalRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ServiceIntervalRulesTable> {
  $$ServiceIntervalRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get vehicleId =>
      $composableBuilder(column: $table.vehicleId, builder: (column) => column);

  GeneratedColumn<String> get costTier =>
      $composableBuilder(column: $table.costTier, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<dynamic>, String> get serviceSchedule =>
      $composableBuilder(
        column: $table.serviceSchedule,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<Map<String, dynamic>, String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get lastVerified => $composableBuilder(
    column: $table.lastVerified,
    builder: (column) => column,
  );
}

class $$ServiceIntervalRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ServiceIntervalRulesTable,
          ServiceIntervalRuleRow,
          $$ServiceIntervalRulesTableFilterComposer,
          $$ServiceIntervalRulesTableOrderingComposer,
          $$ServiceIntervalRulesTableAnnotationComposer,
          $$ServiceIntervalRulesTableCreateCompanionBuilder,
          $$ServiceIntervalRulesTableUpdateCompanionBuilder,
          (
            ServiceIntervalRuleRow,
            BaseReferences<
              _$AppDatabase,
              $ServiceIntervalRulesTable,
              ServiceIntervalRuleRow
            >,
          ),
          ServiceIntervalRuleRow,
          PrefetchHooks Function()
        > {
  $$ServiceIntervalRulesTableTableManager(
    _$AppDatabase db,
    $ServiceIntervalRulesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ServiceIntervalRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ServiceIntervalRulesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ServiceIntervalRulesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> vehicleId = const Value.absent(),
                Value<String> costTier = const Value.absent(),
                Value<List<dynamic>> serviceSchedule = const Value.absent(),
                Value<Map<String, dynamic>> source = const Value.absent(),
                Value<String> lastVerified = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ServiceIntervalRulesCompanion(
                vehicleId: vehicleId,
                costTier: costTier,
                serviceSchedule: serviceSchedule,
                source: source,
                lastVerified: lastVerified,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String vehicleId,
                required String costTier,
                required List<dynamic> serviceSchedule,
                required Map<String, dynamic> source,
                required String lastVerified,
                Value<int> rowid = const Value.absent(),
              }) => ServiceIntervalRulesCompanion.insert(
                vehicleId: vehicleId,
                costTier: costTier,
                serviceSchedule: serviceSchedule,
                source: source,
                lastVerified: lastVerified,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ServiceIntervalRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ServiceIntervalRulesTable,
      ServiceIntervalRuleRow,
      $$ServiceIntervalRulesTableFilterComposer,
      $$ServiceIntervalRulesTableOrderingComposer,
      $$ServiceIntervalRulesTableAnnotationComposer,
      $$ServiceIntervalRulesTableCreateCompanionBuilder,
      $$ServiceIntervalRulesTableUpdateCompanionBuilder,
      (
        ServiceIntervalRuleRow,
        BaseReferences<
          _$AppDatabase,
          $ServiceIntervalRulesTable,
          ServiceIntervalRuleRow
        >,
      ),
      ServiceIntervalRuleRow,
      PrefetchHooks Function()
    >;
typedef $$WarrantyRulesTableCreateCompanionBuilder =
    WarrantyRulesCompanion Function({
      required String brandId,
      required String brand,
      Value<int?> warrantyPeriodMonths,
      Value<int?> warrantyPeriodKm,
      Value<int?> paidServiceWindowDays,
      required String disclaimerNote,
      required List<dynamic> conditions,
      required Map<String, dynamic> source,
      required String lastVerified,
      Value<int> rowid,
    });
typedef $$WarrantyRulesTableUpdateCompanionBuilder =
    WarrantyRulesCompanion Function({
      Value<String> brandId,
      Value<String> brand,
      Value<int?> warrantyPeriodMonths,
      Value<int?> warrantyPeriodKm,
      Value<int?> paidServiceWindowDays,
      Value<String> disclaimerNote,
      Value<List<dynamic>> conditions,
      Value<Map<String, dynamic>> source,
      Value<String> lastVerified,
      Value<int> rowid,
    });

class $$WarrantyRulesTableFilterComposer
    extends Composer<_$AppDatabase, $WarrantyRulesTable> {
  $$WarrantyRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get brandId => $composableBuilder(
    column: $table.brandId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get brand => $composableBuilder(
    column: $table.brand,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get warrantyPeriodMonths => $composableBuilder(
    column: $table.warrantyPeriodMonths,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get warrantyPeriodKm => $composableBuilder(
    column: $table.warrantyPeriodKm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get paidServiceWindowDays => $composableBuilder(
    column: $table.paidServiceWindowDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get disclaimerNote => $composableBuilder(
    column: $table.disclaimerNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<dynamic>, List<dynamic>, String>
  get conditions => $composableBuilder(
    column: $table.conditions,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<
    Map<String, dynamic>,
    Map<String, dynamic>,
    String
  >
  get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get lastVerified => $composableBuilder(
    column: $table.lastVerified,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WarrantyRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $WarrantyRulesTable> {
  $$WarrantyRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get brandId => $composableBuilder(
    column: $table.brandId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get brand => $composableBuilder(
    column: $table.brand,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get warrantyPeriodMonths => $composableBuilder(
    column: $table.warrantyPeriodMonths,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get warrantyPeriodKm => $composableBuilder(
    column: $table.warrantyPeriodKm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get paidServiceWindowDays => $composableBuilder(
    column: $table.paidServiceWindowDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get disclaimerNote => $composableBuilder(
    column: $table.disclaimerNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get conditions => $composableBuilder(
    column: $table.conditions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastVerified => $composableBuilder(
    column: $table.lastVerified,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WarrantyRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $WarrantyRulesTable> {
  $$WarrantyRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get brandId =>
      $composableBuilder(column: $table.brandId, builder: (column) => column);

  GeneratedColumn<String> get brand =>
      $composableBuilder(column: $table.brand, builder: (column) => column);

  GeneratedColumn<int> get warrantyPeriodMonths => $composableBuilder(
    column: $table.warrantyPeriodMonths,
    builder: (column) => column,
  );

  GeneratedColumn<int> get warrantyPeriodKm => $composableBuilder(
    column: $table.warrantyPeriodKm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get paidServiceWindowDays => $composableBuilder(
    column: $table.paidServiceWindowDays,
    builder: (column) => column,
  );

  GeneratedColumn<String> get disclaimerNote => $composableBuilder(
    column: $table.disclaimerNote,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<List<dynamic>, String> get conditions =>
      $composableBuilder(
        column: $table.conditions,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<Map<String, dynamic>, String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get lastVerified => $composableBuilder(
    column: $table.lastVerified,
    builder: (column) => column,
  );
}

class $$WarrantyRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WarrantyRulesTable,
          WarrantyRuleRow,
          $$WarrantyRulesTableFilterComposer,
          $$WarrantyRulesTableOrderingComposer,
          $$WarrantyRulesTableAnnotationComposer,
          $$WarrantyRulesTableCreateCompanionBuilder,
          $$WarrantyRulesTableUpdateCompanionBuilder,
          (
            WarrantyRuleRow,
            BaseReferences<_$AppDatabase, $WarrantyRulesTable, WarrantyRuleRow>,
          ),
          WarrantyRuleRow,
          PrefetchHooks Function()
        > {
  $$WarrantyRulesTableTableManager(_$AppDatabase db, $WarrantyRulesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WarrantyRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WarrantyRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WarrantyRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> brandId = const Value.absent(),
                Value<String> brand = const Value.absent(),
                Value<int?> warrantyPeriodMonths = const Value.absent(),
                Value<int?> warrantyPeriodKm = const Value.absent(),
                Value<int?> paidServiceWindowDays = const Value.absent(),
                Value<String> disclaimerNote = const Value.absent(),
                Value<List<dynamic>> conditions = const Value.absent(),
                Value<Map<String, dynamic>> source = const Value.absent(),
                Value<String> lastVerified = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WarrantyRulesCompanion(
                brandId: brandId,
                brand: brand,
                warrantyPeriodMonths: warrantyPeriodMonths,
                warrantyPeriodKm: warrantyPeriodKm,
                paidServiceWindowDays: paidServiceWindowDays,
                disclaimerNote: disclaimerNote,
                conditions: conditions,
                source: source,
                lastVerified: lastVerified,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String brandId,
                required String brand,
                Value<int?> warrantyPeriodMonths = const Value.absent(),
                Value<int?> warrantyPeriodKm = const Value.absent(),
                Value<int?> paidServiceWindowDays = const Value.absent(),
                required String disclaimerNote,
                required List<dynamic> conditions,
                required Map<String, dynamic> source,
                required String lastVerified,
                Value<int> rowid = const Value.absent(),
              }) => WarrantyRulesCompanion.insert(
                brandId: brandId,
                brand: brand,
                warrantyPeriodMonths: warrantyPeriodMonths,
                warrantyPeriodKm: warrantyPeriodKm,
                paidServiceWindowDays: paidServiceWindowDays,
                disclaimerNote: disclaimerNote,
                conditions: conditions,
                source: source,
                lastVerified: lastVerified,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WarrantyRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WarrantyRulesTable,
      WarrantyRuleRow,
      $$WarrantyRulesTableFilterComposer,
      $$WarrantyRulesTableOrderingComposer,
      $$WarrantyRulesTableAnnotationComposer,
      $$WarrantyRulesTableCreateCompanionBuilder,
      $$WarrantyRulesTableUpdateCompanionBuilder,
      (
        WarrantyRuleRow,
        BaseReferences<_$AppDatabase, $WarrantyRulesTable, WarrantyRuleRow>,
      ),
      WarrantyRuleRow,
      PrefetchHooks Function()
    >;
typedef $$UnresolvedBikeCapturesTableCreateCompanionBuilder =
    UnresolvedBikeCapturesCompanion Function({
      Value<int> id,
      required String brand,
      required String model,
      required String variant,
      Value<String?> requestedVariant,
      required int selectedYear,
      Value<double?> displacement,
      required String status,
      Value<String?> vehicleId,
      Value<DateTime?> resolvedAt,
    });
typedef $$UnresolvedBikeCapturesTableUpdateCompanionBuilder =
    UnresolvedBikeCapturesCompanion Function({
      Value<int> id,
      Value<String> brand,
      Value<String> model,
      Value<String> variant,
      Value<String?> requestedVariant,
      Value<int> selectedYear,
      Value<double?> displacement,
      Value<String> status,
      Value<String?> vehicleId,
      Value<DateTime?> resolvedAt,
    });

class $$UnresolvedBikeCapturesTableFilterComposer
    extends Composer<_$AppDatabase, $UnresolvedBikeCapturesTable> {
  $$UnresolvedBikeCapturesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get brand => $composableBuilder(
    column: $table.brand,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variant => $composableBuilder(
    column: $table.variant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get requestedVariant => $composableBuilder(
    column: $table.requestedVariant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get selectedYear => $composableBuilder(
    column: $table.selectedYear,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get displacement => $composableBuilder(
    column: $table.displacement,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get vehicleId => $composableBuilder(
    column: $table.vehicleId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UnresolvedBikeCapturesTableOrderingComposer
    extends Composer<_$AppDatabase, $UnresolvedBikeCapturesTable> {
  $$UnresolvedBikeCapturesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get brand => $composableBuilder(
    column: $table.brand,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variant => $composableBuilder(
    column: $table.variant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get requestedVariant => $composableBuilder(
    column: $table.requestedVariant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get selectedYear => $composableBuilder(
    column: $table.selectedYear,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get displacement => $composableBuilder(
    column: $table.displacement,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get vehicleId => $composableBuilder(
    column: $table.vehicleId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UnresolvedBikeCapturesTableAnnotationComposer
    extends Composer<_$AppDatabase, $UnresolvedBikeCapturesTable> {
  $$UnresolvedBikeCapturesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get brand =>
      $composableBuilder(column: $table.brand, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<String> get variant =>
      $composableBuilder(column: $table.variant, builder: (column) => column);

  GeneratedColumn<String> get requestedVariant => $composableBuilder(
    column: $table.requestedVariant,
    builder: (column) => column,
  );

  GeneratedColumn<int> get selectedYear => $composableBuilder(
    column: $table.selectedYear,
    builder: (column) => column,
  );

  GeneratedColumn<double> get displacement => $composableBuilder(
    column: $table.displacement,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get vehicleId =>
      $composableBuilder(column: $table.vehicleId, builder: (column) => column);

  GeneratedColumn<DateTime> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => column,
  );
}

class $$UnresolvedBikeCapturesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UnresolvedBikeCapturesTable,
          UnresolvedBikeCaptureRow,
          $$UnresolvedBikeCapturesTableFilterComposer,
          $$UnresolvedBikeCapturesTableOrderingComposer,
          $$UnresolvedBikeCapturesTableAnnotationComposer,
          $$UnresolvedBikeCapturesTableCreateCompanionBuilder,
          $$UnresolvedBikeCapturesTableUpdateCompanionBuilder,
          (
            UnresolvedBikeCaptureRow,
            BaseReferences<
              _$AppDatabase,
              $UnresolvedBikeCapturesTable,
              UnresolvedBikeCaptureRow
            >,
          ),
          UnresolvedBikeCaptureRow,
          PrefetchHooks Function()
        > {
  $$UnresolvedBikeCapturesTableTableManager(
    _$AppDatabase db,
    $UnresolvedBikeCapturesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UnresolvedBikeCapturesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$UnresolvedBikeCapturesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$UnresolvedBikeCapturesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> brand = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<String> variant = const Value.absent(),
                Value<String?> requestedVariant = const Value.absent(),
                Value<int> selectedYear = const Value.absent(),
                Value<double?> displacement = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> vehicleId = const Value.absent(),
                Value<DateTime?> resolvedAt = const Value.absent(),
              }) => UnresolvedBikeCapturesCompanion(
                id: id,
                brand: brand,
                model: model,
                variant: variant,
                requestedVariant: requestedVariant,
                selectedYear: selectedYear,
                displacement: displacement,
                status: status,
                vehicleId: vehicleId,
                resolvedAt: resolvedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String brand,
                required String model,
                required String variant,
                Value<String?> requestedVariant = const Value.absent(),
                required int selectedYear,
                Value<double?> displacement = const Value.absent(),
                required String status,
                Value<String?> vehicleId = const Value.absent(),
                Value<DateTime?> resolvedAt = const Value.absent(),
              }) => UnresolvedBikeCapturesCompanion.insert(
                id: id,
                brand: brand,
                model: model,
                variant: variant,
                requestedVariant: requestedVariant,
                selectedYear: selectedYear,
                displacement: displacement,
                status: status,
                vehicleId: vehicleId,
                resolvedAt: resolvedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UnresolvedBikeCapturesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UnresolvedBikeCapturesTable,
      UnresolvedBikeCaptureRow,
      $$UnresolvedBikeCapturesTableFilterComposer,
      $$UnresolvedBikeCapturesTableOrderingComposer,
      $$UnresolvedBikeCapturesTableAnnotationComposer,
      $$UnresolvedBikeCapturesTableCreateCompanionBuilder,
      $$UnresolvedBikeCapturesTableUpdateCompanionBuilder,
      (
        UnresolvedBikeCaptureRow,
        BaseReferences<
          _$AppDatabase,
          $UnresolvedBikeCapturesTable,
          UnresolvedBikeCaptureRow
        >,
      ),
      UnresolvedBikeCaptureRow,
      PrefetchHooks Function()
    >;
typedef $$FillUpsTableCreateCompanionBuilder =
    FillUpsCompanion Function({
      required String id,
      Value<String?> bikeId,
      required DateTime timestamp,
      required double litres,
      required int odometerKm,
      Value<bool> isFullTank,
      Value<bool> odometerWasReset,
      Value<double?> costInr,
      Value<double?> ocrConfidence,
      Value<bool> wasManuallyCorrected,
      Value<List<dynamic>> correctedFields,
      Value<String?> odometerPhotoUrl,
      Value<String?> pumpMeterPhotoUrl,
      Value<String?> odometerOcrRawText,
      Value<String?> pumpMeterOcrRawText,
      Value<bool> pendingSync,
      required DateTime updatedAt,
      Value<DateTime?> authoritativeUpdatedAt,
      Value<int> retryCount,
      Value<int> rowid,
    });
typedef $$FillUpsTableUpdateCompanionBuilder =
    FillUpsCompanion Function({
      Value<String> id,
      Value<String?> bikeId,
      Value<DateTime> timestamp,
      Value<double> litres,
      Value<int> odometerKm,
      Value<bool> isFullTank,
      Value<bool> odometerWasReset,
      Value<double?> costInr,
      Value<double?> ocrConfidence,
      Value<bool> wasManuallyCorrected,
      Value<List<dynamic>> correctedFields,
      Value<String?> odometerPhotoUrl,
      Value<String?> pumpMeterPhotoUrl,
      Value<String?> odometerOcrRawText,
      Value<String?> pumpMeterOcrRawText,
      Value<bool> pendingSync,
      Value<DateTime> updatedAt,
      Value<DateTime?> authoritativeUpdatedAt,
      Value<int> retryCount,
      Value<int> rowid,
    });

class $$FillUpsTableFilterComposer
    extends Composer<_$AppDatabase, $FillUpsTable> {
  $$FillUpsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get litres => $composableBuilder(
    column: $table.litres,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get odometerKm => $composableBuilder(
    column: $table.odometerKm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isFullTank => $composableBuilder(
    column: $table.isFullTank,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get odometerWasReset => $composableBuilder(
    column: $table.odometerWasReset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get costInr => $composableBuilder(
    column: $table.costInr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get ocrConfidence => $composableBuilder(
    column: $table.ocrConfidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get wasManuallyCorrected => $composableBuilder(
    column: $table.wasManuallyCorrected,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<dynamic>, List<dynamic>, String>
  get correctedFields => $composableBuilder(
    column: $table.correctedFields,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get odometerPhotoUrl => $composableBuilder(
    column: $table.odometerPhotoUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pumpMeterPhotoUrl => $composableBuilder(
    column: $table.pumpMeterPhotoUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get odometerOcrRawText => $composableBuilder(
    column: $table.odometerOcrRawText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pumpMeterOcrRawText => $composableBuilder(
    column: $table.pumpMeterOcrRawText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FillUpsTableOrderingComposer
    extends Composer<_$AppDatabase, $FillUpsTable> {
  $$FillUpsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get litres => $composableBuilder(
    column: $table.litres,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get odometerKm => $composableBuilder(
    column: $table.odometerKm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isFullTank => $composableBuilder(
    column: $table.isFullTank,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get odometerWasReset => $composableBuilder(
    column: $table.odometerWasReset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get costInr => $composableBuilder(
    column: $table.costInr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get ocrConfidence => $composableBuilder(
    column: $table.ocrConfidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get wasManuallyCorrected => $composableBuilder(
    column: $table.wasManuallyCorrected,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get correctedFields => $composableBuilder(
    column: $table.correctedFields,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get odometerPhotoUrl => $composableBuilder(
    column: $table.odometerPhotoUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pumpMeterPhotoUrl => $composableBuilder(
    column: $table.pumpMeterPhotoUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get odometerOcrRawText => $composableBuilder(
    column: $table.odometerOcrRawText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pumpMeterOcrRawText => $composableBuilder(
    column: $table.pumpMeterOcrRawText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FillUpsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FillUpsTable> {
  $$FillUpsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get bikeId =>
      $composableBuilder(column: $table.bikeId, builder: (column) => column);

  GeneratedColumn<DateTime> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<double> get litres =>
      $composableBuilder(column: $table.litres, builder: (column) => column);

  GeneratedColumn<int> get odometerKm => $composableBuilder(
    column: $table.odometerKm,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isFullTank => $composableBuilder(
    column: $table.isFullTank,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get odometerWasReset => $composableBuilder(
    column: $table.odometerWasReset,
    builder: (column) => column,
  );

  GeneratedColumn<double> get costInr =>
      $composableBuilder(column: $table.costInr, builder: (column) => column);

  GeneratedColumn<double> get ocrConfidence => $composableBuilder(
    column: $table.ocrConfidence,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get wasManuallyCorrected => $composableBuilder(
    column: $table.wasManuallyCorrected,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<List<dynamic>, String> get correctedFields =>
      $composableBuilder(
        column: $table.correctedFields,
        builder: (column) => column,
      );

  GeneratedColumn<String> get odometerPhotoUrl => $composableBuilder(
    column: $table.odometerPhotoUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pumpMeterPhotoUrl => $composableBuilder(
    column: $table.pumpMeterPhotoUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get odometerOcrRawText => $composableBuilder(
    column: $table.odometerOcrRawText,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pumpMeterOcrRawText => $composableBuilder(
    column: $table.pumpMeterOcrRawText,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );
}

class $$FillUpsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FillUpsTable,
          FillUpRow,
          $$FillUpsTableFilterComposer,
          $$FillUpsTableOrderingComposer,
          $$FillUpsTableAnnotationComposer,
          $$FillUpsTableCreateCompanionBuilder,
          $$FillUpsTableUpdateCompanionBuilder,
          (FillUpRow, BaseReferences<_$AppDatabase, $FillUpsTable, FillUpRow>),
          FillUpRow,
          PrefetchHooks Function()
        > {
  $$FillUpsTableTableManager(_$AppDatabase db, $FillUpsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FillUpsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FillUpsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FillUpsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> bikeId = const Value.absent(),
                Value<DateTime> timestamp = const Value.absent(),
                Value<double> litres = const Value.absent(),
                Value<int> odometerKm = const Value.absent(),
                Value<bool> isFullTank = const Value.absent(),
                Value<bool> odometerWasReset = const Value.absent(),
                Value<double?> costInr = const Value.absent(),
                Value<double?> ocrConfidence = const Value.absent(),
                Value<bool> wasManuallyCorrected = const Value.absent(),
                Value<List<dynamic>> correctedFields = const Value.absent(),
                Value<String?> odometerPhotoUrl = const Value.absent(),
                Value<String?> pumpMeterPhotoUrl = const Value.absent(),
                Value<String?> odometerOcrRawText = const Value.absent(),
                Value<String?> pumpMeterOcrRawText = const Value.absent(),
                Value<bool> pendingSync = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FillUpsCompanion(
                id: id,
                bikeId: bikeId,
                timestamp: timestamp,
                litres: litres,
                odometerKm: odometerKm,
                isFullTank: isFullTank,
                odometerWasReset: odometerWasReset,
                costInr: costInr,
                ocrConfidence: ocrConfidence,
                wasManuallyCorrected: wasManuallyCorrected,
                correctedFields: correctedFields,
                odometerPhotoUrl: odometerPhotoUrl,
                pumpMeterPhotoUrl: pumpMeterPhotoUrl,
                odometerOcrRawText: odometerOcrRawText,
                pumpMeterOcrRawText: pumpMeterOcrRawText,
                pendingSync: pendingSync,
                updatedAt: updatedAt,
                authoritativeUpdatedAt: authoritativeUpdatedAt,
                retryCount: retryCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> bikeId = const Value.absent(),
                required DateTime timestamp,
                required double litres,
                required int odometerKm,
                Value<bool> isFullTank = const Value.absent(),
                Value<bool> odometerWasReset = const Value.absent(),
                Value<double?> costInr = const Value.absent(),
                Value<double?> ocrConfidence = const Value.absent(),
                Value<bool> wasManuallyCorrected = const Value.absent(),
                Value<List<dynamic>> correctedFields = const Value.absent(),
                Value<String?> odometerPhotoUrl = const Value.absent(),
                Value<String?> pumpMeterPhotoUrl = const Value.absent(),
                Value<String?> odometerOcrRawText = const Value.absent(),
                Value<String?> pumpMeterOcrRawText = const Value.absent(),
                Value<bool> pendingSync = const Value.absent(),
                required DateTime updatedAt,
                Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FillUpsCompanion.insert(
                id: id,
                bikeId: bikeId,
                timestamp: timestamp,
                litres: litres,
                odometerKm: odometerKm,
                isFullTank: isFullTank,
                odometerWasReset: odometerWasReset,
                costInr: costInr,
                ocrConfidence: ocrConfidence,
                wasManuallyCorrected: wasManuallyCorrected,
                correctedFields: correctedFields,
                odometerPhotoUrl: odometerPhotoUrl,
                pumpMeterPhotoUrl: pumpMeterPhotoUrl,
                odometerOcrRawText: odometerOcrRawText,
                pumpMeterOcrRawText: pumpMeterOcrRawText,
                pendingSync: pendingSync,
                updatedAt: updatedAt,
                authoritativeUpdatedAt: authoritativeUpdatedAt,
                retryCount: retryCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FillUpsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FillUpsTable,
      FillUpRow,
      $$FillUpsTableFilterComposer,
      $$FillUpsTableOrderingComposer,
      $$FillUpsTableAnnotationComposer,
      $$FillUpsTableCreateCompanionBuilder,
      $$FillUpsTableUpdateCompanionBuilder,
      (FillUpRow, BaseReferences<_$AppDatabase, $FillUpsTable, FillUpRow>),
      FillUpRow,
      PrefetchHooks Function()
    >;
typedef $$SyncQueueEntriesTableCreateCompanionBuilder =
    SyncQueueEntriesCompanion Function({
      Value<int> id,
      required String ownerUid,
      required String entityType,
      required String entityId,
      required String parentPath,
      required String operation,
      required String syncStatus,
      Value<int> retryCount,
      Value<SyncFailureCode?> failureCode,
      Value<String?> errorReason,
      required DateTime createdAt,
      Value<DateTime?> lastAttemptedAt,
    });
typedef $$SyncQueueEntriesTableUpdateCompanionBuilder =
    SyncQueueEntriesCompanion Function({
      Value<int> id,
      Value<String> ownerUid,
      Value<String> entityType,
      Value<String> entityId,
      Value<String> parentPath,
      Value<String> operation,
      Value<String> syncStatus,
      Value<int> retryCount,
      Value<SyncFailureCode?> failureCode,
      Value<String?> errorReason,
      Value<DateTime> createdAt,
      Value<DateTime?> lastAttemptedAt,
    });

class $$SyncQueueEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $SyncQueueEntriesTable> {
  $$SyncQueueEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentPath => $composableBuilder(
    column: $table.parentPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<SyncFailureCode?, SyncFailureCode, String>
  get failureCode => $composableBuilder(
    column: $table.failureCode,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get errorReason => $composableBuilder(
    column: $table.errorReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastAttemptedAt => $composableBuilder(
    column: $table.lastAttemptedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncQueueEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncQueueEntriesTable> {
  $$SyncQueueEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentPath => $composableBuilder(
    column: $table.parentPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get failureCode => $composableBuilder(
    column: $table.failureCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorReason => $composableBuilder(
    column: $table.errorReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastAttemptedAt => $composableBuilder(
    column: $table.lastAttemptedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncQueueEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncQueueEntriesTable> {
  $$SyncQueueEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get ownerUid =>
      $composableBuilder(column: $table.ownerUid, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get parentPath => $composableBuilder(
    column: $table.parentPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<SyncFailureCode?, String> get failureCode =>
      $composableBuilder(
        column: $table.failureCode,
        builder: (column) => column,
      );

  GeneratedColumn<String> get errorReason => $composableBuilder(
    column: $table.errorReason,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastAttemptedAt => $composableBuilder(
    column: $table.lastAttemptedAt,
    builder: (column) => column,
  );
}

class $$SyncQueueEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncQueueEntriesTable,
          SyncQueueEntryRow,
          $$SyncQueueEntriesTableFilterComposer,
          $$SyncQueueEntriesTableOrderingComposer,
          $$SyncQueueEntriesTableAnnotationComposer,
          $$SyncQueueEntriesTableCreateCompanionBuilder,
          $$SyncQueueEntriesTableUpdateCompanionBuilder,
          (
            SyncQueueEntryRow,
            BaseReferences<
              _$AppDatabase,
              $SyncQueueEntriesTable,
              SyncQueueEntryRow
            >,
          ),
          SyncQueueEntryRow,
          PrefetchHooks Function()
        > {
  $$SyncQueueEntriesTableTableManager(
    _$AppDatabase db,
    $SyncQueueEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncQueueEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncQueueEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncQueueEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> ownerUid = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> parentPath = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<SyncFailureCode?> failureCode = const Value.absent(),
                Value<String?> errorReason = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime?> lastAttemptedAt = const Value.absent(),
              }) => SyncQueueEntriesCompanion(
                id: id,
                ownerUid: ownerUid,
                entityType: entityType,
                entityId: entityId,
                parentPath: parentPath,
                operation: operation,
                syncStatus: syncStatus,
                retryCount: retryCount,
                failureCode: failureCode,
                errorReason: errorReason,
                createdAt: createdAt,
                lastAttemptedAt: lastAttemptedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String ownerUid,
                required String entityType,
                required String entityId,
                required String parentPath,
                required String operation,
                required String syncStatus,
                Value<int> retryCount = const Value.absent(),
                Value<SyncFailureCode?> failureCode = const Value.absent(),
                Value<String?> errorReason = const Value.absent(),
                required DateTime createdAt,
                Value<DateTime?> lastAttemptedAt = const Value.absent(),
              }) => SyncQueueEntriesCompanion.insert(
                id: id,
                ownerUid: ownerUid,
                entityType: entityType,
                entityId: entityId,
                parentPath: parentPath,
                operation: operation,
                syncStatus: syncStatus,
                retryCount: retryCount,
                failureCode: failureCode,
                errorReason: errorReason,
                createdAt: createdAt,
                lastAttemptedAt: lastAttemptedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncQueueEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncQueueEntriesTable,
      SyncQueueEntryRow,
      $$SyncQueueEntriesTableFilterComposer,
      $$SyncQueueEntriesTableOrderingComposer,
      $$SyncQueueEntriesTableAnnotationComposer,
      $$SyncQueueEntriesTableCreateCompanionBuilder,
      $$SyncQueueEntriesTableUpdateCompanionBuilder,
      (
        SyncQueueEntryRow,
        BaseReferences<
          _$AppDatabase,
          $SyncQueueEntriesTable,
          SyncQueueEntryRow
        >,
      ),
      SyncQueueEntryRow,
      PrefetchHooks Function()
    >;
typedef $$RiderMetricsTableCreateCompanionBuilder =
    RiderMetricsCompanion Function({
      required String ownerUid,
      Value<int> fillUpsLogged,
      Value<int> servicesLogged,
      Value<int> ridesLogged,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$RiderMetricsTableUpdateCompanionBuilder =
    RiderMetricsCompanion Function({
      Value<String> ownerUid,
      Value<int> fillUpsLogged,
      Value<int> servicesLogged,
      Value<int> ridesLogged,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$RiderMetricsTableFilterComposer
    extends Composer<_$AppDatabase, $RiderMetricsTable> {
  $$RiderMetricsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fillUpsLogged => $composableBuilder(
    column: $table.fillUpsLogged,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get servicesLogged => $composableBuilder(
    column: $table.servicesLogged,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ridesLogged => $composableBuilder(
    column: $table.ridesLogged,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RiderMetricsTableOrderingComposer
    extends Composer<_$AppDatabase, $RiderMetricsTable> {
  $$RiderMetricsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fillUpsLogged => $composableBuilder(
    column: $table.fillUpsLogged,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get servicesLogged => $composableBuilder(
    column: $table.servicesLogged,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ridesLogged => $composableBuilder(
    column: $table.ridesLogged,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RiderMetricsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RiderMetricsTable> {
  $$RiderMetricsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownerUid =>
      $composableBuilder(column: $table.ownerUid, builder: (column) => column);

  GeneratedColumn<int> get fillUpsLogged => $composableBuilder(
    column: $table.fillUpsLogged,
    builder: (column) => column,
  );

  GeneratedColumn<int> get servicesLogged => $composableBuilder(
    column: $table.servicesLogged,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ridesLogged => $composableBuilder(
    column: $table.ridesLogged,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$RiderMetricsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RiderMetricsTable,
          RiderMetricsRow,
          $$RiderMetricsTableFilterComposer,
          $$RiderMetricsTableOrderingComposer,
          $$RiderMetricsTableAnnotationComposer,
          $$RiderMetricsTableCreateCompanionBuilder,
          $$RiderMetricsTableUpdateCompanionBuilder,
          (
            RiderMetricsRow,
            BaseReferences<_$AppDatabase, $RiderMetricsTable, RiderMetricsRow>,
          ),
          RiderMetricsRow,
          PrefetchHooks Function()
        > {
  $$RiderMetricsTableTableManager(_$AppDatabase db, $RiderMetricsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RiderMetricsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RiderMetricsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RiderMetricsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ownerUid = const Value.absent(),
                Value<int> fillUpsLogged = const Value.absent(),
                Value<int> servicesLogged = const Value.absent(),
                Value<int> ridesLogged = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RiderMetricsCompanion(
                ownerUid: ownerUid,
                fillUpsLogged: fillUpsLogged,
                servicesLogged: servicesLogged,
                ridesLogged: ridesLogged,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownerUid,
                Value<int> fillUpsLogged = const Value.absent(),
                Value<int> servicesLogged = const Value.absent(),
                Value<int> ridesLogged = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => RiderMetricsCompanion.insert(
                ownerUid: ownerUid,
                fillUpsLogged: fillUpsLogged,
                servicesLogged: servicesLogged,
                ridesLogged: ridesLogged,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RiderMetricsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RiderMetricsTable,
      RiderMetricsRow,
      $$RiderMetricsTableFilterComposer,
      $$RiderMetricsTableOrderingComposer,
      $$RiderMetricsTableAnnotationComposer,
      $$RiderMetricsTableCreateCompanionBuilder,
      $$RiderMetricsTableUpdateCompanionBuilder,
      (
        RiderMetricsRow,
        BaseReferences<_$AppDatabase, $RiderMetricsTable, RiderMetricsRow>,
      ),
      RiderMetricsRow,
      PrefetchHooks Function()
    >;
typedef $$SyncWatermarksTableCreateCompanionBuilder =
    SyncWatermarksCompanion Function({
      required String scope,
      required String ownerUid,
      required String bikeId,
      Value<int?> lastTsMillis,
      Value<String?> lastDocId,
      Value<bool> legacyDone,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$SyncWatermarksTableUpdateCompanionBuilder =
    SyncWatermarksCompanion Function({
      Value<String> scope,
      Value<String> ownerUid,
      Value<String> bikeId,
      Value<int?> lastTsMillis,
      Value<String?> lastDocId,
      Value<bool> legacyDone,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$SyncWatermarksTableFilterComposer
    extends Composer<_$AppDatabase, $SyncWatermarksTable> {
  $$SyncWatermarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastTsMillis => $composableBuilder(
    column: $table.lastTsMillis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastDocId => $composableBuilder(
    column: $table.lastDocId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get legacyDone => $composableBuilder(
    column: $table.legacyDone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncWatermarksTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncWatermarksTable> {
  $$SyncWatermarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastTsMillis => $composableBuilder(
    column: $table.lastTsMillis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastDocId => $composableBuilder(
    column: $table.lastDocId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get legacyDone => $composableBuilder(
    column: $table.legacyDone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncWatermarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncWatermarksTable> {
  $$SyncWatermarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<String> get ownerUid =>
      $composableBuilder(column: $table.ownerUid, builder: (column) => column);

  GeneratedColumn<String> get bikeId =>
      $composableBuilder(column: $table.bikeId, builder: (column) => column);

  GeneratedColumn<int> get lastTsMillis => $composableBuilder(
    column: $table.lastTsMillis,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastDocId =>
      $composableBuilder(column: $table.lastDocId, builder: (column) => column);

  GeneratedColumn<bool> get legacyDone => $composableBuilder(
    column: $table.legacyDone,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SyncWatermarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncWatermarksTable,
          SyncWatermark,
          $$SyncWatermarksTableFilterComposer,
          $$SyncWatermarksTableOrderingComposer,
          $$SyncWatermarksTableAnnotationComposer,
          $$SyncWatermarksTableCreateCompanionBuilder,
          $$SyncWatermarksTableUpdateCompanionBuilder,
          (
            SyncWatermark,
            BaseReferences<_$AppDatabase, $SyncWatermarksTable, SyncWatermark>,
          ),
          SyncWatermark,
          PrefetchHooks Function()
        > {
  $$SyncWatermarksTableTableManager(
    _$AppDatabase db,
    $SyncWatermarksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncWatermarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncWatermarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncWatermarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> scope = const Value.absent(),
                Value<String> ownerUid = const Value.absent(),
                Value<String> bikeId = const Value.absent(),
                Value<int?> lastTsMillis = const Value.absent(),
                Value<String?> lastDocId = const Value.absent(),
                Value<bool> legacyDone = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncWatermarksCompanion(
                scope: scope,
                ownerUid: ownerUid,
                bikeId: bikeId,
                lastTsMillis: lastTsMillis,
                lastDocId: lastDocId,
                legacyDone: legacyDone,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String scope,
                required String ownerUid,
                required String bikeId,
                Value<int?> lastTsMillis = const Value.absent(),
                Value<String?> lastDocId = const Value.absent(),
                Value<bool> legacyDone = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncWatermarksCompanion.insert(
                scope: scope,
                ownerUid: ownerUid,
                bikeId: bikeId,
                lastTsMillis: lastTsMillis,
                lastDocId: lastDocId,
                legacyDone: legacyDone,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncWatermarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncWatermarksTable,
      SyncWatermark,
      $$SyncWatermarksTableFilterComposer,
      $$SyncWatermarksTableOrderingComposer,
      $$SyncWatermarksTableAnnotationComposer,
      $$SyncWatermarksTableCreateCompanionBuilder,
      $$SyncWatermarksTableUpdateCompanionBuilder,
      (
        SyncWatermark,
        BaseReferences<_$AppDatabase, $SyncWatermarksTable, SyncWatermark>,
      ),
      SyncWatermark,
      PrefetchHooks Function()
    >;
typedef $$SyncConflictsTableCreateCompanionBuilder =
    SyncConflictsCompanion Function({
      Value<int> id,
      required String entityType,
      required String entityId,
      required String loserPayload,
      required DateTime loserUpdatedAt,
      Value<DateTime?> winnerUpdatedAt,
      required DateTime capturedAt,
      required String reason,
      Value<bool> resolved,
      Value<DateTime?> resolvedAt,
    });
typedef $$SyncConflictsTableUpdateCompanionBuilder =
    SyncConflictsCompanion Function({
      Value<int> id,
      Value<String> entityType,
      Value<String> entityId,
      Value<String> loserPayload,
      Value<DateTime> loserUpdatedAt,
      Value<DateTime?> winnerUpdatedAt,
      Value<DateTime> capturedAt,
      Value<String> reason,
      Value<bool> resolved,
      Value<DateTime?> resolvedAt,
    });

class $$SyncConflictsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncConflictsTable> {
  $$SyncConflictsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loserPayload => $composableBuilder(
    column: $table.loserPayload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get loserUpdatedAt => $composableBuilder(
    column: $table.loserUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get winnerUpdatedAt => $composableBuilder(
    column: $table.winnerUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get resolved => $composableBuilder(
    column: $table.resolved,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncConflictsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncConflictsTable> {
  $$SyncConflictsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loserPayload => $composableBuilder(
    column: $table.loserPayload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get loserUpdatedAt => $composableBuilder(
    column: $table.loserUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get winnerUpdatedAt => $composableBuilder(
    column: $table.winnerUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get resolved => $composableBuilder(
    column: $table.resolved,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncConflictsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncConflictsTable> {
  $$SyncConflictsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get loserPayload => $composableBuilder(
    column: $table.loserPayload,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get loserUpdatedAt => $composableBuilder(
    column: $table.loserUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get winnerUpdatedAt => $composableBuilder(
    column: $table.winnerUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<bool> get resolved =>
      $composableBuilder(column: $table.resolved, builder: (column) => column);

  GeneratedColumn<DateTime> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => column,
  );
}

class $$SyncConflictsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncConflictsTable,
          SyncConflict,
          $$SyncConflictsTableFilterComposer,
          $$SyncConflictsTableOrderingComposer,
          $$SyncConflictsTableAnnotationComposer,
          $$SyncConflictsTableCreateCompanionBuilder,
          $$SyncConflictsTableUpdateCompanionBuilder,
          (
            SyncConflict,
            BaseReferences<_$AppDatabase, $SyncConflictsTable, SyncConflict>,
          ),
          SyncConflict,
          PrefetchHooks Function()
        > {
  $$SyncConflictsTableTableManager(_$AppDatabase db, $SyncConflictsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncConflictsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncConflictsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncConflictsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> loserPayload = const Value.absent(),
                Value<DateTime> loserUpdatedAt = const Value.absent(),
                Value<DateTime?> winnerUpdatedAt = const Value.absent(),
                Value<DateTime> capturedAt = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<bool> resolved = const Value.absent(),
                Value<DateTime?> resolvedAt = const Value.absent(),
              }) => SyncConflictsCompanion(
                id: id,
                entityType: entityType,
                entityId: entityId,
                loserPayload: loserPayload,
                loserUpdatedAt: loserUpdatedAt,
                winnerUpdatedAt: winnerUpdatedAt,
                capturedAt: capturedAt,
                reason: reason,
                resolved: resolved,
                resolvedAt: resolvedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String entityType,
                required String entityId,
                required String loserPayload,
                required DateTime loserUpdatedAt,
                Value<DateTime?> winnerUpdatedAt = const Value.absent(),
                required DateTime capturedAt,
                required String reason,
                Value<bool> resolved = const Value.absent(),
                Value<DateTime?> resolvedAt = const Value.absent(),
              }) => SyncConflictsCompanion.insert(
                id: id,
                entityType: entityType,
                entityId: entityId,
                loserPayload: loserPayload,
                loserUpdatedAt: loserUpdatedAt,
                winnerUpdatedAt: winnerUpdatedAt,
                capturedAt: capturedAt,
                reason: reason,
                resolved: resolved,
                resolvedAt: resolvedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncConflictsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncConflictsTable,
      SyncConflict,
      $$SyncConflictsTableFilterComposer,
      $$SyncConflictsTableOrderingComposer,
      $$SyncConflictsTableAnnotationComposer,
      $$SyncConflictsTableCreateCompanionBuilder,
      $$SyncConflictsTableUpdateCompanionBuilder,
      (
        SyncConflict,
        BaseReferences<_$AppDatabase, $SyncConflictsTable, SyncConflict>,
      ),
      SyncConflict,
      PrefetchHooks Function()
    >;
typedef $$ServiceRecordsTableCreateCompanionBuilder =
    ServiceRecordsCompanion Function({
      required String id,
      required String bikeId,
      required String serviceType,
      required int odometerKm,
      required DateTime serviceDate,
      Value<double?> costInr,
      Value<int?> serviceNumber,
      Value<List<dynamic>> maintenanceItems,
      Value<String?> workshop,
      Value<String?> notes,
      Value<bool?> isScheduledRepair,
      Value<bool> pendingSync,
      required DateTime updatedAt,
      Value<DateTime?> authoritativeUpdatedAt,
      Value<int> retryCount,
      Value<int> rowid,
    });
typedef $$ServiceRecordsTableUpdateCompanionBuilder =
    ServiceRecordsCompanion Function({
      Value<String> id,
      Value<String> bikeId,
      Value<String> serviceType,
      Value<int> odometerKm,
      Value<DateTime> serviceDate,
      Value<double?> costInr,
      Value<int?> serviceNumber,
      Value<List<dynamic>> maintenanceItems,
      Value<String?> workshop,
      Value<String?> notes,
      Value<bool?> isScheduledRepair,
      Value<bool> pendingSync,
      Value<DateTime> updatedAt,
      Value<DateTime?> authoritativeUpdatedAt,
      Value<int> retryCount,
      Value<int> rowid,
    });

class $$ServiceRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $ServiceRecordsTable> {
  $$ServiceRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serviceType => $composableBuilder(
    column: $table.serviceType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get odometerKm => $composableBuilder(
    column: $table.odometerKm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get serviceDate => $composableBuilder(
    column: $table.serviceDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get costInr => $composableBuilder(
    column: $table.costInr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serviceNumber => $composableBuilder(
    column: $table.serviceNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<dynamic>, List<dynamic>, String>
  get maintenanceItems => $composableBuilder(
    column: $table.maintenanceItems,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get workshop => $composableBuilder(
    column: $table.workshop,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isScheduledRepair => $composableBuilder(
    column: $table.isScheduledRepair,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ServiceRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $ServiceRecordsTable> {
  $$ServiceRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serviceType => $composableBuilder(
    column: $table.serviceType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get odometerKm => $composableBuilder(
    column: $table.odometerKm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get serviceDate => $composableBuilder(
    column: $table.serviceDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get costInr => $composableBuilder(
    column: $table.costInr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serviceNumber => $composableBuilder(
    column: $table.serviceNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get maintenanceItems => $composableBuilder(
    column: $table.maintenanceItems,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get workshop => $composableBuilder(
    column: $table.workshop,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isScheduledRepair => $composableBuilder(
    column: $table.isScheduledRepair,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ServiceRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ServiceRecordsTable> {
  $$ServiceRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get bikeId =>
      $composableBuilder(column: $table.bikeId, builder: (column) => column);

  GeneratedColumn<String> get serviceType => $composableBuilder(
    column: $table.serviceType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get odometerKm => $composableBuilder(
    column: $table.odometerKm,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get serviceDate => $composableBuilder(
    column: $table.serviceDate,
    builder: (column) => column,
  );

  GeneratedColumn<double> get costInr =>
      $composableBuilder(column: $table.costInr, builder: (column) => column);

  GeneratedColumn<int> get serviceNumber => $composableBuilder(
    column: $table.serviceNumber,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<List<dynamic>, String>
  get maintenanceItems => $composableBuilder(
    column: $table.maintenanceItems,
    builder: (column) => column,
  );

  GeneratedColumn<String> get workshop =>
      $composableBuilder(column: $table.workshop, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<bool> get isScheduledRepair => $composableBuilder(
    column: $table.isScheduledRepair,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );
}

class $$ServiceRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ServiceRecordsTable,
          ServiceRecordRow,
          $$ServiceRecordsTableFilterComposer,
          $$ServiceRecordsTableOrderingComposer,
          $$ServiceRecordsTableAnnotationComposer,
          $$ServiceRecordsTableCreateCompanionBuilder,
          $$ServiceRecordsTableUpdateCompanionBuilder,
          (
            ServiceRecordRow,
            BaseReferences<
              _$AppDatabase,
              $ServiceRecordsTable,
              ServiceRecordRow
            >,
          ),
          ServiceRecordRow,
          PrefetchHooks Function()
        > {
  $$ServiceRecordsTableTableManager(
    _$AppDatabase db,
    $ServiceRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ServiceRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ServiceRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ServiceRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> bikeId = const Value.absent(),
                Value<String> serviceType = const Value.absent(),
                Value<int> odometerKm = const Value.absent(),
                Value<DateTime> serviceDate = const Value.absent(),
                Value<double?> costInr = const Value.absent(),
                Value<int?> serviceNumber = const Value.absent(),
                Value<List<dynamic>> maintenanceItems = const Value.absent(),
                Value<String?> workshop = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<bool?> isScheduledRepair = const Value.absent(),
                Value<bool> pendingSync = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ServiceRecordsCompanion(
                id: id,
                bikeId: bikeId,
                serviceType: serviceType,
                odometerKm: odometerKm,
                serviceDate: serviceDate,
                costInr: costInr,
                serviceNumber: serviceNumber,
                maintenanceItems: maintenanceItems,
                workshop: workshop,
                notes: notes,
                isScheduledRepair: isScheduledRepair,
                pendingSync: pendingSync,
                updatedAt: updatedAt,
                authoritativeUpdatedAt: authoritativeUpdatedAt,
                retryCount: retryCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String bikeId,
                required String serviceType,
                required int odometerKm,
                required DateTime serviceDate,
                Value<double?> costInr = const Value.absent(),
                Value<int?> serviceNumber = const Value.absent(),
                Value<List<dynamic>> maintenanceItems = const Value.absent(),
                Value<String?> workshop = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<bool?> isScheduledRepair = const Value.absent(),
                Value<bool> pendingSync = const Value.absent(),
                required DateTime updatedAt,
                Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ServiceRecordsCompanion.insert(
                id: id,
                bikeId: bikeId,
                serviceType: serviceType,
                odometerKm: odometerKm,
                serviceDate: serviceDate,
                costInr: costInr,
                serviceNumber: serviceNumber,
                maintenanceItems: maintenanceItems,
                workshop: workshop,
                notes: notes,
                isScheduledRepair: isScheduledRepair,
                pendingSync: pendingSync,
                updatedAt: updatedAt,
                authoritativeUpdatedAt: authoritativeUpdatedAt,
                retryCount: retryCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ServiceRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ServiceRecordsTable,
      ServiceRecordRow,
      $$ServiceRecordsTableFilterComposer,
      $$ServiceRecordsTableOrderingComposer,
      $$ServiceRecordsTableAnnotationComposer,
      $$ServiceRecordsTableCreateCompanionBuilder,
      $$ServiceRecordsTableUpdateCompanionBuilder,
      (
        ServiceRecordRow,
        BaseReferences<_$AppDatabase, $ServiceRecordsTable, ServiceRecordRow>,
      ),
      ServiceRecordRow,
      PrefetchHooks Function()
    >;
typedef $$RiderDocumentsTableCreateCompanionBuilder =
    RiderDocumentsCompanion Function({
      required String id,
      required String bikeId,
      required String docType,
      required String docNumber,
      required DateTime issueDate,
      required DateTime expiryDate,
      Value<String?> claimNumber,
      Value<String?> issuer,
      Value<List<dynamic>> photoUrls,
      Value<bool> pendingSync,
      required DateTime updatedAt,
      Value<DateTime?> authoritativeUpdatedAt,
      Value<int> retryCount,
      Value<int> rowid,
    });
typedef $$RiderDocumentsTableUpdateCompanionBuilder =
    RiderDocumentsCompanion Function({
      Value<String> id,
      Value<String> bikeId,
      Value<String> docType,
      Value<String> docNumber,
      Value<DateTime> issueDate,
      Value<DateTime> expiryDate,
      Value<String?> claimNumber,
      Value<String?> issuer,
      Value<List<dynamic>> photoUrls,
      Value<bool> pendingSync,
      Value<DateTime> updatedAt,
      Value<DateTime?> authoritativeUpdatedAt,
      Value<int> retryCount,
      Value<int> rowid,
    });

class $$RiderDocumentsTableFilterComposer
    extends Composer<_$AppDatabase, $RiderDocumentsTable> {
  $$RiderDocumentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get docType => $composableBuilder(
    column: $table.docType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get docNumber => $composableBuilder(
    column: $table.docNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get issueDate => $composableBuilder(
    column: $table.issueDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get expiryDate => $composableBuilder(
    column: $table.expiryDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get claimNumber => $composableBuilder(
    column: $table.claimNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get issuer => $composableBuilder(
    column: $table.issuer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<dynamic>, List<dynamic>, String>
  get photoUrls => $composableBuilder(
    column: $table.photoUrls,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RiderDocumentsTableOrderingComposer
    extends Composer<_$AppDatabase, $RiderDocumentsTable> {
  $$RiderDocumentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get docType => $composableBuilder(
    column: $table.docType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get docNumber => $composableBuilder(
    column: $table.docNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get issueDate => $composableBuilder(
    column: $table.issueDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get expiryDate => $composableBuilder(
    column: $table.expiryDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get claimNumber => $composableBuilder(
    column: $table.claimNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get issuer => $composableBuilder(
    column: $table.issuer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get photoUrls => $composableBuilder(
    column: $table.photoUrls,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RiderDocumentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RiderDocumentsTable> {
  $$RiderDocumentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get bikeId =>
      $composableBuilder(column: $table.bikeId, builder: (column) => column);

  GeneratedColumn<String> get docType =>
      $composableBuilder(column: $table.docType, builder: (column) => column);

  GeneratedColumn<String> get docNumber =>
      $composableBuilder(column: $table.docNumber, builder: (column) => column);

  GeneratedColumn<DateTime> get issueDate =>
      $composableBuilder(column: $table.issueDate, builder: (column) => column);

  GeneratedColumn<DateTime> get expiryDate => $composableBuilder(
    column: $table.expiryDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get claimNumber => $composableBuilder(
    column: $table.claimNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get issuer =>
      $composableBuilder(column: $table.issuer, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<dynamic>, String> get photoUrls =>
      $composableBuilder(column: $table.photoUrls, builder: (column) => column);

  GeneratedColumn<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );
}

class $$RiderDocumentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RiderDocumentsTable,
          DocumentRow,
          $$RiderDocumentsTableFilterComposer,
          $$RiderDocumentsTableOrderingComposer,
          $$RiderDocumentsTableAnnotationComposer,
          $$RiderDocumentsTableCreateCompanionBuilder,
          $$RiderDocumentsTableUpdateCompanionBuilder,
          (
            DocumentRow,
            BaseReferences<_$AppDatabase, $RiderDocumentsTable, DocumentRow>,
          ),
          DocumentRow,
          PrefetchHooks Function()
        > {
  $$RiderDocumentsTableTableManager(
    _$AppDatabase db,
    $RiderDocumentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RiderDocumentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RiderDocumentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RiderDocumentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> bikeId = const Value.absent(),
                Value<String> docType = const Value.absent(),
                Value<String> docNumber = const Value.absent(),
                Value<DateTime> issueDate = const Value.absent(),
                Value<DateTime> expiryDate = const Value.absent(),
                Value<String?> claimNumber = const Value.absent(),
                Value<String?> issuer = const Value.absent(),
                Value<List<dynamic>> photoUrls = const Value.absent(),
                Value<bool> pendingSync = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RiderDocumentsCompanion(
                id: id,
                bikeId: bikeId,
                docType: docType,
                docNumber: docNumber,
                issueDate: issueDate,
                expiryDate: expiryDate,
                claimNumber: claimNumber,
                issuer: issuer,
                photoUrls: photoUrls,
                pendingSync: pendingSync,
                updatedAt: updatedAt,
                authoritativeUpdatedAt: authoritativeUpdatedAt,
                retryCount: retryCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String bikeId,
                required String docType,
                required String docNumber,
                required DateTime issueDate,
                required DateTime expiryDate,
                Value<String?> claimNumber = const Value.absent(),
                Value<String?> issuer = const Value.absent(),
                Value<List<dynamic>> photoUrls = const Value.absent(),
                Value<bool> pendingSync = const Value.absent(),
                required DateTime updatedAt,
                Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RiderDocumentsCompanion.insert(
                id: id,
                bikeId: bikeId,
                docType: docType,
                docNumber: docNumber,
                issueDate: issueDate,
                expiryDate: expiryDate,
                claimNumber: claimNumber,
                issuer: issuer,
                photoUrls: photoUrls,
                pendingSync: pendingSync,
                updatedAt: updatedAt,
                authoritativeUpdatedAt: authoritativeUpdatedAt,
                retryCount: retryCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RiderDocumentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RiderDocumentsTable,
      DocumentRow,
      $$RiderDocumentsTableFilterComposer,
      $$RiderDocumentsTableOrderingComposer,
      $$RiderDocumentsTableAnnotationComposer,
      $$RiderDocumentsTableCreateCompanionBuilder,
      $$RiderDocumentsTableUpdateCompanionBuilder,
      (
        DocumentRow,
        BaseReferences<_$AppDatabase, $RiderDocumentsTable, DocumentRow>,
      ),
      DocumentRow,
      PrefetchHooks Function()
    >;
typedef $$RidesTableCreateCompanionBuilder =
    RidesCompanion Function({
      required String id,
      required String bikeId,
      required String status,
      required DateTime startedAt,
      Value<DateTime?> endedAt,
      Value<double?> distanceKm,
      Value<String?> trackBlob,
      Value<int> pointCount,
      Value<bool> pendingSync,
      required DateTime updatedAt,
      Value<DateTime?> authoritativeUpdatedAt,
      Value<int> retryCount,
      Value<int> rowid,
    });
typedef $$RidesTableUpdateCompanionBuilder =
    RidesCompanion Function({
      Value<String> id,
      Value<String> bikeId,
      Value<String> status,
      Value<DateTime> startedAt,
      Value<DateTime?> endedAt,
      Value<double?> distanceKm,
      Value<String?> trackBlob,
      Value<int> pointCount,
      Value<bool> pendingSync,
      Value<DateTime> updatedAt,
      Value<DateTime?> authoritativeUpdatedAt,
      Value<int> retryCount,
      Value<int> rowid,
    });

class $$RidesTableFilterComposer extends Composer<_$AppDatabase, $RidesTable> {
  $$RidesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackBlob => $composableBuilder(
    column: $table.trackBlob,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RidesTableOrderingComposer
    extends Composer<_$AppDatabase, $RidesTable> {
  $$RidesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackBlob => $composableBuilder(
    column: $table.trackBlob,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RidesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RidesTable> {
  $$RidesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get bikeId =>
      $composableBuilder(column: $table.bikeId, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => column,
  );

  GeneratedColumn<String> get trackBlob =>
      $composableBuilder(column: $table.trackBlob, builder: (column) => column);

  GeneratedColumn<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get authoritativeUpdatedAt => $composableBuilder(
    column: $table.authoritativeUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );
}

class $$RidesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RidesTable,
          RideRow,
          $$RidesTableFilterComposer,
          $$RidesTableOrderingComposer,
          $$RidesTableAnnotationComposer,
          $$RidesTableCreateCompanionBuilder,
          $$RidesTableUpdateCompanionBuilder,
          (RideRow, BaseReferences<_$AppDatabase, $RidesTable, RideRow>),
          RideRow,
          PrefetchHooks Function()
        > {
  $$RidesTableTableManager(_$AppDatabase db, $RidesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RidesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RidesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RidesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> bikeId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<double?> distanceKm = const Value.absent(),
                Value<String?> trackBlob = const Value.absent(),
                Value<int> pointCount = const Value.absent(),
                Value<bool> pendingSync = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RidesCompanion(
                id: id,
                bikeId: bikeId,
                status: status,
                startedAt: startedAt,
                endedAt: endedAt,
                distanceKm: distanceKm,
                trackBlob: trackBlob,
                pointCount: pointCount,
                pendingSync: pendingSync,
                updatedAt: updatedAt,
                authoritativeUpdatedAt: authoritativeUpdatedAt,
                retryCount: retryCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String bikeId,
                required String status,
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                Value<double?> distanceKm = const Value.absent(),
                Value<String?> trackBlob = const Value.absent(),
                Value<int> pointCount = const Value.absent(),
                Value<bool> pendingSync = const Value.absent(),
                required DateTime updatedAt,
                Value<DateTime?> authoritativeUpdatedAt = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RidesCompanion.insert(
                id: id,
                bikeId: bikeId,
                status: status,
                startedAt: startedAt,
                endedAt: endedAt,
                distanceKm: distanceKm,
                trackBlob: trackBlob,
                pointCount: pointCount,
                pendingSync: pendingSync,
                updatedAt: updatedAt,
                authoritativeUpdatedAt: authoritativeUpdatedAt,
                retryCount: retryCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RidesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RidesTable,
      RideRow,
      $$RidesTableFilterComposer,
      $$RidesTableOrderingComposer,
      $$RidesTableAnnotationComposer,
      $$RidesTableCreateCompanionBuilder,
      $$RidesTableUpdateCompanionBuilder,
      (RideRow, BaseReferences<_$AppDatabase, $RidesTable, RideRow>),
      RideRow,
      PrefetchHooks Function()
    >;
typedef $$RidePointsTableCreateCompanionBuilder =
    RidePointsCompanion Function({
      required String rideId,
      required int sequence,
      required double latitude,
      required double longitude,
      Value<double?> accuracyMeters,
      Value<double?> altitudeMeters,
      required DateTime providerTimestamp,
      required DateTime observedAt,
      Value<int> rowid,
    });
typedef $$RidePointsTableUpdateCompanionBuilder =
    RidePointsCompanion Function({
      Value<String> rideId,
      Value<int> sequence,
      Value<double> latitude,
      Value<double> longitude,
      Value<double?> accuracyMeters,
      Value<double?> altitudeMeters,
      Value<DateTime> providerTimestamp,
      Value<DateTime> observedAt,
      Value<int> rowid,
    });

class $$RidePointsTableFilterComposer
    extends Composer<_$AppDatabase, $RidePointsTable> {
  $$RidePointsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracyMeters => $composableBuilder(
    column: $table.accuracyMeters,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitudeMeters => $composableBuilder(
    column: $table.altitudeMeters,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get providerTimestamp => $composableBuilder(
    column: $table.providerTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RidePointsTableOrderingComposer
    extends Composer<_$AppDatabase, $RidePointsTable> {
  $$RidePointsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracyMeters => $composableBuilder(
    column: $table.accuracyMeters,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitudeMeters => $composableBuilder(
    column: $table.altitudeMeters,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get providerTimestamp => $composableBuilder(
    column: $table.providerTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RidePointsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RidePointsTable> {
  $$RidePointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get rideId =>
      $composableBuilder(column: $table.rideId, builder: (column) => column);

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<double> get accuracyMeters => $composableBuilder(
    column: $table.accuracyMeters,
    builder: (column) => column,
  );

  GeneratedColumn<double> get altitudeMeters => $composableBuilder(
    column: $table.altitudeMeters,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get providerTimestamp => $composableBuilder(
    column: $table.providerTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => column,
  );
}

class $$RidePointsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RidePointsTable,
          RidePointRow,
          $$RidePointsTableFilterComposer,
          $$RidePointsTableOrderingComposer,
          $$RidePointsTableAnnotationComposer,
          $$RidePointsTableCreateCompanionBuilder,
          $$RidePointsTableUpdateCompanionBuilder,
          (
            RidePointRow,
            BaseReferences<_$AppDatabase, $RidePointsTable, RidePointRow>,
          ),
          RidePointRow,
          PrefetchHooks Function()
        > {
  $$RidePointsTableTableManager(_$AppDatabase db, $RidePointsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RidePointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RidePointsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RidePointsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> rideId = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<double> latitude = const Value.absent(),
                Value<double> longitude = const Value.absent(),
                Value<double?> accuracyMeters = const Value.absent(),
                Value<double?> altitudeMeters = const Value.absent(),
                Value<DateTime> providerTimestamp = const Value.absent(),
                Value<DateTime> observedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RidePointsCompanion(
                rideId: rideId,
                sequence: sequence,
                latitude: latitude,
                longitude: longitude,
                accuracyMeters: accuracyMeters,
                altitudeMeters: altitudeMeters,
                providerTimestamp: providerTimestamp,
                observedAt: observedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String rideId,
                required int sequence,
                required double latitude,
                required double longitude,
                Value<double?> accuracyMeters = const Value.absent(),
                Value<double?> altitudeMeters = const Value.absent(),
                required DateTime providerTimestamp,
                required DateTime observedAt,
                Value<int> rowid = const Value.absent(),
              }) => RidePointsCompanion.insert(
                rideId: rideId,
                sequence: sequence,
                latitude: latitude,
                longitude: longitude,
                accuracyMeters: accuracyMeters,
                altitudeMeters: altitudeMeters,
                providerTimestamp: providerTimestamp,
                observedAt: observedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RidePointsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RidePointsTable,
      RidePointRow,
      $$RidePointsTableFilterComposer,
      $$RidePointsTableOrderingComposer,
      $$RidePointsTableAnnotationComposer,
      $$RidePointsTableCreateCompanionBuilder,
      $$RidePointsTableUpdateCompanionBuilder,
      (
        RidePointRow,
        BaseReferences<_$AppDatabase, $RidePointsTable, RidePointRow>,
      ),
      RidePointRow,
      PrefetchHooks Function()
    >;
typedef $$ReminderSettingsTableCreateCompanionBuilder =
    ReminderSettingsCompanion Function({
      required String ownerUid,
      Value<bool> serviceEnabled,
      Value<int> serviceLeadDays,
      Value<bool> insuranceEnabled,
      Value<int> insuranceLeadDays,
      Value<bool> pucEnabled,
      Value<int> pucLeadDays,
      Value<bool> coverageEnabled,
      Value<int> coverageLeadDays,
      Value<int> rowid,
    });
typedef $$ReminderSettingsTableUpdateCompanionBuilder =
    ReminderSettingsCompanion Function({
      Value<String> ownerUid,
      Value<bool> serviceEnabled,
      Value<int> serviceLeadDays,
      Value<bool> insuranceEnabled,
      Value<int> insuranceLeadDays,
      Value<bool> pucEnabled,
      Value<int> pucLeadDays,
      Value<bool> coverageEnabled,
      Value<int> coverageLeadDays,
      Value<int> rowid,
    });

class $$ReminderSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $ReminderSettingsTable> {
  $$ReminderSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get serviceEnabled => $composableBuilder(
    column: $table.serviceEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serviceLeadDays => $composableBuilder(
    column: $table.serviceLeadDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get insuranceEnabled => $composableBuilder(
    column: $table.insuranceEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get insuranceLeadDays => $composableBuilder(
    column: $table.insuranceLeadDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pucEnabled => $composableBuilder(
    column: $table.pucEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pucLeadDays => $composableBuilder(
    column: $table.pucLeadDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get coverageEnabled => $composableBuilder(
    column: $table.coverageEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get coverageLeadDays => $composableBuilder(
    column: $table.coverageLeadDays,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReminderSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReminderSettingsTable> {
  $$ReminderSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get serviceEnabled => $composableBuilder(
    column: $table.serviceEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serviceLeadDays => $composableBuilder(
    column: $table.serviceLeadDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get insuranceEnabled => $composableBuilder(
    column: $table.insuranceEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get insuranceLeadDays => $composableBuilder(
    column: $table.insuranceLeadDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pucEnabled => $composableBuilder(
    column: $table.pucEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pucLeadDays => $composableBuilder(
    column: $table.pucLeadDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get coverageEnabled => $composableBuilder(
    column: $table.coverageEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get coverageLeadDays => $composableBuilder(
    column: $table.coverageLeadDays,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReminderSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReminderSettingsTable> {
  $$ReminderSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownerUid =>
      $composableBuilder(column: $table.ownerUid, builder: (column) => column);

  GeneratedColumn<bool> get serviceEnabled => $composableBuilder(
    column: $table.serviceEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get serviceLeadDays => $composableBuilder(
    column: $table.serviceLeadDays,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get insuranceEnabled => $composableBuilder(
    column: $table.insuranceEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get insuranceLeadDays => $composableBuilder(
    column: $table.insuranceLeadDays,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get pucEnabled => $composableBuilder(
    column: $table.pucEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pucLeadDays => $composableBuilder(
    column: $table.pucLeadDays,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get coverageEnabled => $composableBuilder(
    column: $table.coverageEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get coverageLeadDays => $composableBuilder(
    column: $table.coverageLeadDays,
    builder: (column) => column,
  );
}

class $$ReminderSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReminderSettingsTable,
          ReminderSetting,
          $$ReminderSettingsTableFilterComposer,
          $$ReminderSettingsTableOrderingComposer,
          $$ReminderSettingsTableAnnotationComposer,
          $$ReminderSettingsTableCreateCompanionBuilder,
          $$ReminderSettingsTableUpdateCompanionBuilder,
          (
            ReminderSetting,
            BaseReferences<
              _$AppDatabase,
              $ReminderSettingsTable,
              ReminderSetting
            >,
          ),
          ReminderSetting,
          PrefetchHooks Function()
        > {
  $$ReminderSettingsTableTableManager(
    _$AppDatabase db,
    $ReminderSettingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReminderSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReminderSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReminderSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ownerUid = const Value.absent(),
                Value<bool> serviceEnabled = const Value.absent(),
                Value<int> serviceLeadDays = const Value.absent(),
                Value<bool> insuranceEnabled = const Value.absent(),
                Value<int> insuranceLeadDays = const Value.absent(),
                Value<bool> pucEnabled = const Value.absent(),
                Value<int> pucLeadDays = const Value.absent(),
                Value<bool> coverageEnabled = const Value.absent(),
                Value<int> coverageLeadDays = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReminderSettingsCompanion(
                ownerUid: ownerUid,
                serviceEnabled: serviceEnabled,
                serviceLeadDays: serviceLeadDays,
                insuranceEnabled: insuranceEnabled,
                insuranceLeadDays: insuranceLeadDays,
                pucEnabled: pucEnabled,
                pucLeadDays: pucLeadDays,
                coverageEnabled: coverageEnabled,
                coverageLeadDays: coverageLeadDays,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownerUid,
                Value<bool> serviceEnabled = const Value.absent(),
                Value<int> serviceLeadDays = const Value.absent(),
                Value<bool> insuranceEnabled = const Value.absent(),
                Value<int> insuranceLeadDays = const Value.absent(),
                Value<bool> pucEnabled = const Value.absent(),
                Value<int> pucLeadDays = const Value.absent(),
                Value<bool> coverageEnabled = const Value.absent(),
                Value<int> coverageLeadDays = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReminderSettingsCompanion.insert(
                ownerUid: ownerUid,
                serviceEnabled: serviceEnabled,
                serviceLeadDays: serviceLeadDays,
                insuranceEnabled: insuranceEnabled,
                insuranceLeadDays: insuranceLeadDays,
                pucEnabled: pucEnabled,
                pucLeadDays: pucLeadDays,
                coverageEnabled: coverageEnabled,
                coverageLeadDays: coverageLeadDays,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReminderSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReminderSettingsTable,
      ReminderSetting,
      $$ReminderSettingsTableFilterComposer,
      $$ReminderSettingsTableOrderingComposer,
      $$ReminderSettingsTableAnnotationComposer,
      $$ReminderSettingsTableCreateCompanionBuilder,
      $$ReminderSettingsTableUpdateCompanionBuilder,
      (
        ReminderSetting,
        BaseReferences<_$AppDatabase, $ReminderSettingsTable, ReminderSetting>,
      ),
      ReminderSetting,
      PrefetchHooks Function()
    >;
typedef $$ReminderScheduledTableCreateCompanionBuilder =
    ReminderScheduledCompanion Function({
      required String id,
      required String ownerUid,
      required String category,
      required int fireAtMillis,
      required String title,
      required String body,
      Value<int> rowid,
    });
typedef $$ReminderScheduledTableUpdateCompanionBuilder =
    ReminderScheduledCompanion Function({
      Value<String> id,
      Value<String> ownerUid,
      Value<String> category,
      Value<int> fireAtMillis,
      Value<String> title,
      Value<String> body,
      Value<int> rowid,
    });

class $$ReminderScheduledTableFilterComposer
    extends Composer<_$AppDatabase, $ReminderScheduledTable> {
  $$ReminderScheduledTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fireAtMillis => $composableBuilder(
    column: $table.fireAtMillis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReminderScheduledTableOrderingComposer
    extends Composer<_$AppDatabase, $ReminderScheduledTable> {
  $$ReminderScheduledTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fireAtMillis => $composableBuilder(
    column: $table.fireAtMillis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReminderScheduledTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReminderScheduledTable> {
  $$ReminderScheduledTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get ownerUid =>
      $composableBuilder(column: $table.ownerUid, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get fireAtMillis => $composableBuilder(
    column: $table.fireAtMillis,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);
}

class $$ReminderScheduledTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReminderScheduledTable,
          ScheduledReminderRow,
          $$ReminderScheduledTableFilterComposer,
          $$ReminderScheduledTableOrderingComposer,
          $$ReminderScheduledTableAnnotationComposer,
          $$ReminderScheduledTableCreateCompanionBuilder,
          $$ReminderScheduledTableUpdateCompanionBuilder,
          (
            ScheduledReminderRow,
            BaseReferences<
              _$AppDatabase,
              $ReminderScheduledTable,
              ScheduledReminderRow
            >,
          ),
          ScheduledReminderRow,
          PrefetchHooks Function()
        > {
  $$ReminderScheduledTableTableManager(
    _$AppDatabase db,
    $ReminderScheduledTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReminderScheduledTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReminderScheduledTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReminderScheduledTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> ownerUid = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<int> fireAtMillis = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReminderScheduledCompanion(
                id: id,
                ownerUid: ownerUid,
                category: category,
                fireAtMillis: fireAtMillis,
                title: title,
                body: body,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String ownerUid,
                required String category,
                required int fireAtMillis,
                required String title,
                required String body,
                Value<int> rowid = const Value.absent(),
              }) => ReminderScheduledCompanion.insert(
                id: id,
                ownerUid: ownerUid,
                category: category,
                fireAtMillis: fireAtMillis,
                title: title,
                body: body,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReminderScheduledTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReminderScheduledTable,
      ScheduledReminderRow,
      $$ReminderScheduledTableFilterComposer,
      $$ReminderScheduledTableOrderingComposer,
      $$ReminderScheduledTableAnnotationComposer,
      $$ReminderScheduledTableCreateCompanionBuilder,
      $$ReminderScheduledTableUpdateCompanionBuilder,
      (
        ScheduledReminderRow,
        BaseReferences<
          _$AppDatabase,
          $ReminderScheduledTable,
          ScheduledReminderRow
        >,
      ),
      ScheduledReminderRow,
      PrefetchHooks Function()
    >;
typedef $$ReminderDeliveriesTableCreateCompanionBuilder =
    ReminderDeliveriesCompanion Function({
      required String id,
      required int firedAtMillis,
      Value<int> rowid,
    });
typedef $$ReminderDeliveriesTableUpdateCompanionBuilder =
    ReminderDeliveriesCompanion Function({
      Value<String> id,
      Value<int> firedAtMillis,
      Value<int> rowid,
    });

class $$ReminderDeliveriesTableFilterComposer
    extends Composer<_$AppDatabase, $ReminderDeliveriesTable> {
  $$ReminderDeliveriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get firedAtMillis => $composableBuilder(
    column: $table.firedAtMillis,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReminderDeliveriesTableOrderingComposer
    extends Composer<_$AppDatabase, $ReminderDeliveriesTable> {
  $$ReminderDeliveriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get firedAtMillis => $composableBuilder(
    column: $table.firedAtMillis,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReminderDeliveriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReminderDeliveriesTable> {
  $$ReminderDeliveriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get firedAtMillis => $composableBuilder(
    column: $table.firedAtMillis,
    builder: (column) => column,
  );
}

class $$ReminderDeliveriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReminderDeliveriesTable,
          ReminderDeliveryRow,
          $$ReminderDeliveriesTableFilterComposer,
          $$ReminderDeliveriesTableOrderingComposer,
          $$ReminderDeliveriesTableAnnotationComposer,
          $$ReminderDeliveriesTableCreateCompanionBuilder,
          $$ReminderDeliveriesTableUpdateCompanionBuilder,
          (
            ReminderDeliveryRow,
            BaseReferences<
              _$AppDatabase,
              $ReminderDeliveriesTable,
              ReminderDeliveryRow
            >,
          ),
          ReminderDeliveryRow,
          PrefetchHooks Function()
        > {
  $$ReminderDeliveriesTableTableManager(
    _$AppDatabase db,
    $ReminderDeliveriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReminderDeliveriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReminderDeliveriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReminderDeliveriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> firedAtMillis = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReminderDeliveriesCompanion(
                id: id,
                firedAtMillis: firedAtMillis,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int firedAtMillis,
                Value<int> rowid = const Value.absent(),
              }) => ReminderDeliveriesCompanion.insert(
                id: id,
                firedAtMillis: firedAtMillis,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReminderDeliveriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReminderDeliveriesTable,
      ReminderDeliveryRow,
      $$ReminderDeliveriesTableFilterComposer,
      $$ReminderDeliveriesTableOrderingComposer,
      $$ReminderDeliveriesTableAnnotationComposer,
      $$ReminderDeliveriesTableCreateCompanionBuilder,
      $$ReminderDeliveriesTableUpdateCompanionBuilder,
      (
        ReminderDeliveryRow,
        BaseReferences<
          _$AppDatabase,
          $ReminderDeliveriesTable,
          ReminderDeliveryRow
        >,
      ),
      ReminderDeliveryRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$VehiclesTableTableManager get vehicles =>
      $$VehiclesTableTableManager(_db, _db.vehicles);
  $$ServiceIntervalRulesTableTableManager get serviceIntervalRules =>
      $$ServiceIntervalRulesTableTableManager(_db, _db.serviceIntervalRules);
  $$WarrantyRulesTableTableManager get warrantyRules =>
      $$WarrantyRulesTableTableManager(_db, _db.warrantyRules);
  $$UnresolvedBikeCapturesTableTableManager get unresolvedBikeCaptures =>
      $$UnresolvedBikeCapturesTableTableManager(
        _db,
        _db.unresolvedBikeCaptures,
      );
  $$FillUpsTableTableManager get fillUps =>
      $$FillUpsTableTableManager(_db, _db.fillUps);
  $$SyncQueueEntriesTableTableManager get syncQueueEntries =>
      $$SyncQueueEntriesTableTableManager(_db, _db.syncQueueEntries);
  $$RiderMetricsTableTableManager get riderMetrics =>
      $$RiderMetricsTableTableManager(_db, _db.riderMetrics);
  $$SyncWatermarksTableTableManager get syncWatermarks =>
      $$SyncWatermarksTableTableManager(_db, _db.syncWatermarks);
  $$SyncConflictsTableTableManager get syncConflicts =>
      $$SyncConflictsTableTableManager(_db, _db.syncConflicts);
  $$ServiceRecordsTableTableManager get serviceRecords =>
      $$ServiceRecordsTableTableManager(_db, _db.serviceRecords);
  $$RiderDocumentsTableTableManager get riderDocuments =>
      $$RiderDocumentsTableTableManager(_db, _db.riderDocuments);
  $$RidesTableTableManager get rides =>
      $$RidesTableTableManager(_db, _db.rides);
  $$RidePointsTableTableManager get ridePoints =>
      $$RidePointsTableTableManager(_db, _db.ridePoints);
  $$ReminderSettingsTableTableManager get reminderSettings =>
      $$ReminderSettingsTableTableManager(_db, _db.reminderSettings);
  $$ReminderScheduledTableTableManager get reminderScheduled =>
      $$ReminderScheduledTableTableManager(_db, _db.reminderScheduled);
  $$ReminderDeliveriesTableTableManager get reminderDeliveries =>
      $$ReminderDeliveriesTableTableManager(_db, _db.reminderDeliveries);
}
