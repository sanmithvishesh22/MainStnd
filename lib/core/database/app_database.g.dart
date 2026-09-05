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

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $VehiclesTable vehicles = $VehiclesTable(this);
  late final $ServiceIntervalRulesTable serviceIntervalRules =
      $ServiceIntervalRulesTable(this);
  late final $WarrantyRulesTable warrantyRules = $WarrantyRulesTable(this);
  late final $UnresolvedBikeCapturesTable unresolvedBikeCaptures =
      $UnresolvedBikeCapturesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    vehicles,
    serviceIntervalRules,
    warrantyRules,
    unresolvedBikeCaptures,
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
}
