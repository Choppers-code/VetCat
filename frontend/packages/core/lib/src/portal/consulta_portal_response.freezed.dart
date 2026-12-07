// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'consulta_portal_response.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ConsultaPortalResponse {

 int get id;@HoraDePared() DateTime get fecha; String? get motivo; List<String> get diagnosticos; List<String> get tratamientos; List<MedicamentoResponse> get medicamentos;
/// Create a copy of ConsultaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultaPortalResponseCopyWith<ConsultaPortalResponse> get copyWith => _$ConsultaPortalResponseCopyWithImpl<ConsultaPortalResponse>(this as ConsultaPortalResponse, _$identity);

  /// Serializes this ConsultaPortalResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ConsultaPortalResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsultaPortalResponse&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.fecha, _this.fecha) || other.fecha == _this.fecha)&&(identical(other.motivo, _this.motivo) || other.motivo == _this.motivo)&&const DeepCollectionEquality().equals(other.diagnosticos, _this.diagnosticos)&&const DeepCollectionEquality().equals(other.tratamientos, _this.tratamientos)&&const DeepCollectionEquality().equals(other.medicamentos, _this.medicamentos));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ConsultaPortalResponse;
  return Object.hash(runtimeType,_this.id,_this.fecha,_this.motivo,const DeepCollectionEquality().hash(_this.diagnosticos),const DeepCollectionEquality().hash(_this.tratamientos),const DeepCollectionEquality().hash(_this.medicamentos));
}

@override
String toString() {
  final _this = this as ConsultaPortalResponse;
  return 'ConsultaPortalResponse(id: ${_this.id}, fecha: ${_this.fecha}, motivo: ${_this.motivo}, diagnosticos: ${_this.diagnosticos}, tratamientos: ${_this.tratamientos}, medicamentos: ${_this.medicamentos})';
}


}

/// @nodoc
abstract mixin class $ConsultaPortalResponseCopyWith<$Res>  {
  factory $ConsultaPortalResponseCopyWith(ConsultaPortalResponse value, $Res Function(ConsultaPortalResponse) _then) = _$ConsultaPortalResponseCopyWithImpl;
@useResult
$Res call({
 int id,@HoraDePared() DateTime fecha, String? motivo, List<String> diagnosticos, List<String> tratamientos, List<MedicamentoResponse> medicamentos
});




}
/// @nodoc
class _$ConsultaPortalResponseCopyWithImpl<$Res>
    implements $ConsultaPortalResponseCopyWith<$Res> {
  _$ConsultaPortalResponseCopyWithImpl(this._self, this._then);

  final ConsultaPortalResponse _self;
  final $Res Function(ConsultaPortalResponse) _then;

/// Create a copy of ConsultaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? fecha = null,Object? motivo = freezed,Object? diagnosticos = null,Object? tratamientos = null,Object? medicamentos = null,}) {
  return _then(ConsultaPortalResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,fecha: null == fecha ? _self.fecha : fecha // ignore: cast_nullable_to_non_nullable
as DateTime,motivo: freezed == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String?,diagnosticos: null == diagnosticos ? _self.diagnosticos : diagnosticos // ignore: cast_nullable_to_non_nullable
as List<String>,tratamientos: null == tratamientos ? _self.tratamientos : tratamientos // ignore: cast_nullable_to_non_nullable
as List<String>,medicamentos: null == medicamentos ? _self.medicamentos : medicamentos // ignore: cast_nullable_to_non_nullable
as List<MedicamentoResponse>,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsultaPortalResponse].
extension ConsultaPortalResponsePatterns on ConsultaPortalResponse {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsultaPortalResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsultaPortalResponse() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsultaPortalResponse value)  $default,){
final _that = this;
switch (_that) {
case _ConsultaPortalResponse():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsultaPortalResponse value)?  $default,){
final _that = this;
switch (_that) {
case _ConsultaPortalResponse() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id, @HoraDePared()  DateTime fecha,  String? motivo,  List<String> diagnosticos,  List<String> tratamientos,  List<MedicamentoResponse> medicamentos)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsultaPortalResponse() when $default != null:
return $default(_that.id,_that.fecha,_that.motivo,_that.diagnosticos,_that.tratamientos,_that.medicamentos);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id, @HoraDePared()  DateTime fecha,  String? motivo,  List<String> diagnosticos,  List<String> tratamientos,  List<MedicamentoResponse> medicamentos)  $default,) {final _that = this;
switch (_that) {
case _ConsultaPortalResponse():
return $default(_that.id,_that.fecha,_that.motivo,_that.diagnosticos,_that.tratamientos,_that.medicamentos);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id, @HoraDePared()  DateTime fecha,  String? motivo,  List<String> diagnosticos,  List<String> tratamientos,  List<MedicamentoResponse> medicamentos)?  $default,) {final _that = this;
switch (_that) {
case _ConsultaPortalResponse() when $default != null:
return $default(_that.id,_that.fecha,_that.motivo,_that.diagnosticos,_that.tratamientos,_that.medicamentos);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ConsultaPortalResponse implements ConsultaPortalResponse {
  const _ConsultaPortalResponse({required this.id, @HoraDePared() required this.fecha, this.motivo,  List<String> diagnosticos = const <String>[],  List<String> tratamientos = const <String>[],  List<MedicamentoResponse> medicamentos = const <MedicamentoResponse>[]}): _diagnosticos = diagnosticos,_tratamientos = tratamientos,_medicamentos = medicamentos;
  factory _ConsultaPortalResponse.fromJson(Map<String, dynamic> json) => _$ConsultaPortalResponseFromJson(json);

@override final  int id;
@override@HoraDePared() final  DateTime fecha;
@override final  String? motivo;
 final  List<String> _diagnosticos;
@override@JsonKey() List<String> get diagnosticos {
  if (_diagnosticos is EqualUnmodifiableListView) return _diagnosticos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_diagnosticos);
}

 final  List<String> _tratamientos;
@override@JsonKey() List<String> get tratamientos {
  if (_tratamientos is EqualUnmodifiableListView) return _tratamientos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tratamientos);
}

 final  List<MedicamentoResponse> _medicamentos;
@override@JsonKey() List<MedicamentoResponse> get medicamentos {
  if (_medicamentos is EqualUnmodifiableListView) return _medicamentos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_medicamentos);
}


/// Create a copy of ConsultaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultaPortalResponseCopyWith<_ConsultaPortalResponse> get copyWith => __$ConsultaPortalResponseCopyWithImpl<_ConsultaPortalResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultaPortalResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsultaPortalResponse&&(identical(other.id, id) || other.id == id)&&(identical(other.fecha, fecha) || other.fecha == fecha)&&(identical(other.motivo, motivo) || other.motivo == motivo)&&const DeepCollectionEquality().equals(other.diagnosticos, _diagnosticos)&&const DeepCollectionEquality().equals(other.tratamientos, _tratamientos)&&const DeepCollectionEquality().equals(other.medicamentos, _medicamentos));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,fecha,motivo,const DeepCollectionEquality().hash(_diagnosticos),const DeepCollectionEquality().hash(_tratamientos),const DeepCollectionEquality().hash(_medicamentos));
}

@override
String toString() {
    return 'ConsultaPortalResponse(id: $id, fecha: $fecha, motivo: $motivo, diagnosticos: $diagnosticos, tratamientos: $tratamientos, medicamentos: $medicamentos)';
}


}

/// @nodoc
abstract mixin class _$ConsultaPortalResponseCopyWith<$Res> implements $ConsultaPortalResponseCopyWith<$Res> {
  factory _$ConsultaPortalResponseCopyWith(_ConsultaPortalResponse value, $Res Function(_ConsultaPortalResponse) _then) = __$ConsultaPortalResponseCopyWithImpl;
@override @useResult
$Res call({
 int id,@HoraDePared() DateTime fecha, String? motivo, List<String> diagnosticos, List<String> tratamientos, List<MedicamentoResponse> medicamentos
});




}
/// @nodoc
class __$ConsultaPortalResponseCopyWithImpl<$Res>
    implements _$ConsultaPortalResponseCopyWith<$Res> {
  __$ConsultaPortalResponseCopyWithImpl(this._self, this._then);

  final _ConsultaPortalResponse _self;
  final $Res Function(_ConsultaPortalResponse) _then;

/// Create a copy of ConsultaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? fecha = null,Object? motivo = freezed,Object? diagnosticos = null,Object? tratamientos = null,Object? medicamentos = null,}) {
  return _then(_ConsultaPortalResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,fecha: null == fecha ? _self.fecha : fecha // ignore: cast_nullable_to_non_nullable
as DateTime,motivo: freezed == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String?,diagnosticos: null == diagnosticos ? _self._diagnosticos : diagnosticos // ignore: cast_nullable_to_non_nullable
as List<String>,tratamientos: null == tratamientos ? _self._tratamientos : tratamientos // ignore: cast_nullable_to_non_nullable
as List<String>,medicamentos: null == medicamentos ? _self._medicamentos : medicamentos // ignore: cast_nullable_to_non_nullable
as List<MedicamentoResponse>,
  ));
}


}

// dart format on
