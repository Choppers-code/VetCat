// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'consulta_version_resumen_response.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ConsultaVersionResumenResponse {

 int get numero; String? get autorKeycloakId;/// Instante en UTC; la pantalla lo pasa a la hora del dispositivo.
 DateTime? get creadaEn; List<String> get camposCambiados;
/// Create a copy of ConsultaVersionResumenResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultaVersionResumenResponseCopyWith<ConsultaVersionResumenResponse> get copyWith => _$ConsultaVersionResumenResponseCopyWithImpl<ConsultaVersionResumenResponse>(this as ConsultaVersionResumenResponse, _$identity);

  /// Serializes this ConsultaVersionResumenResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ConsultaVersionResumenResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsultaVersionResumenResponse&&(identical(other.numero, _this.numero) || other.numero == _this.numero)&&(identical(other.autorKeycloakId, _this.autorKeycloakId) || other.autorKeycloakId == _this.autorKeycloakId)&&(identical(other.creadaEn, _this.creadaEn) || other.creadaEn == _this.creadaEn)&&const DeepCollectionEquality().equals(other.camposCambiados, _this.camposCambiados));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ConsultaVersionResumenResponse;
  return Object.hash(runtimeType,_this.numero,_this.autorKeycloakId,_this.creadaEn,const DeepCollectionEquality().hash(_this.camposCambiados));
}

@override
String toString() {
  final _this = this as ConsultaVersionResumenResponse;
  return 'ConsultaVersionResumenResponse(numero: ${_this.numero}, autorKeycloakId: ${_this.autorKeycloakId}, creadaEn: ${_this.creadaEn}, camposCambiados: ${_this.camposCambiados})';
}


}

/// @nodoc
abstract mixin class $ConsultaVersionResumenResponseCopyWith<$Res>  {
  factory $ConsultaVersionResumenResponseCopyWith(ConsultaVersionResumenResponse value, $Res Function(ConsultaVersionResumenResponse) _then) = _$ConsultaVersionResumenResponseCopyWithImpl;
@useResult
$Res call({
 int numero, String? autorKeycloakId, DateTime? creadaEn, List<String> camposCambiados
});




}
/// @nodoc
class _$ConsultaVersionResumenResponseCopyWithImpl<$Res>
    implements $ConsultaVersionResumenResponseCopyWith<$Res> {
  _$ConsultaVersionResumenResponseCopyWithImpl(this._self, this._then);

  final ConsultaVersionResumenResponse _self;
  final $Res Function(ConsultaVersionResumenResponse) _then;

/// Create a copy of ConsultaVersionResumenResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? numero = null,Object? autorKeycloakId = freezed,Object? creadaEn = freezed,Object? camposCambiados = null,}) {
  return _then(ConsultaVersionResumenResponse(
numero: null == numero ? _self.numero : numero // ignore: cast_nullable_to_non_nullable
as int,autorKeycloakId: freezed == autorKeycloakId ? _self.autorKeycloakId : autorKeycloakId // ignore: cast_nullable_to_non_nullable
as String?,creadaEn: freezed == creadaEn ? _self.creadaEn : creadaEn // ignore: cast_nullable_to_non_nullable
as DateTime?,camposCambiados: null == camposCambiados ? _self.camposCambiados : camposCambiados // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsultaVersionResumenResponse].
extension ConsultaVersionResumenResponsePatterns on ConsultaVersionResumenResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsultaVersionResumenResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsultaVersionResumenResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsultaVersionResumenResponse value)  $default,){
final _that = this;
switch (_that) {
case _ConsultaVersionResumenResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsultaVersionResumenResponse value)?  $default,){
final _that = this;
switch (_that) {
case _ConsultaVersionResumenResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int numero,  String? autorKeycloakId,  DateTime? creadaEn,  List<String> camposCambiados)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsultaVersionResumenResponse() when $default != null:
return $default(_that.numero,_that.autorKeycloakId,_that.creadaEn,_that.camposCambiados);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int numero,  String? autorKeycloakId,  DateTime? creadaEn,  List<String> camposCambiados)  $default,) {final _that = this;
switch (_that) {
case _ConsultaVersionResumenResponse():
return $default(_that.numero,_that.autorKeycloakId,_that.creadaEn,_that.camposCambiados);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int numero,  String? autorKeycloakId,  DateTime? creadaEn,  List<String> camposCambiados)?  $default,) {final _that = this;
switch (_that) {
case _ConsultaVersionResumenResponse() when $default != null:
return $default(_that.numero,_that.autorKeycloakId,_that.creadaEn,_that.camposCambiados);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ConsultaVersionResumenResponse implements ConsultaVersionResumenResponse {
  const _ConsultaVersionResumenResponse({required this.numero, this.autorKeycloakId, this.creadaEn,  List<String> camposCambiados = const <String>[]}): _camposCambiados = camposCambiados;
  factory _ConsultaVersionResumenResponse.fromJson(Map<String, dynamic> json) => _$ConsultaVersionResumenResponseFromJson(json);

@override final  int numero;
@override final  String? autorKeycloakId;
/// Instante en UTC; la pantalla lo pasa a la hora del dispositivo.
@override final  DateTime? creadaEn;
 final  List<String> _camposCambiados;
@override@JsonKey() List<String> get camposCambiados {
  if (_camposCambiados is EqualUnmodifiableListView) return _camposCambiados;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_camposCambiados);
}


/// Create a copy of ConsultaVersionResumenResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultaVersionResumenResponseCopyWith<_ConsultaVersionResumenResponse> get copyWith => __$ConsultaVersionResumenResponseCopyWithImpl<_ConsultaVersionResumenResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultaVersionResumenResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsultaVersionResumenResponse&&(identical(other.numero, numero) || other.numero == numero)&&(identical(other.autorKeycloakId, autorKeycloakId) || other.autorKeycloakId == autorKeycloakId)&&(identical(other.creadaEn, creadaEn) || other.creadaEn == creadaEn)&&const DeepCollectionEquality().equals(other.camposCambiados, _camposCambiados));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,numero,autorKeycloakId,creadaEn,const DeepCollectionEquality().hash(_camposCambiados));
}

@override
String toString() {
    return 'ConsultaVersionResumenResponse(numero: $numero, autorKeycloakId: $autorKeycloakId, creadaEn: $creadaEn, camposCambiados: $camposCambiados)';
}


}

/// @nodoc
abstract mixin class _$ConsultaVersionResumenResponseCopyWith<$Res> implements $ConsultaVersionResumenResponseCopyWith<$Res> {
  factory _$ConsultaVersionResumenResponseCopyWith(_ConsultaVersionResumenResponse value, $Res Function(_ConsultaVersionResumenResponse) _then) = __$ConsultaVersionResumenResponseCopyWithImpl;
@override @useResult
$Res call({
 int numero, String? autorKeycloakId, DateTime? creadaEn, List<String> camposCambiados
});




}
/// @nodoc
class __$ConsultaVersionResumenResponseCopyWithImpl<$Res>
    implements _$ConsultaVersionResumenResponseCopyWith<$Res> {
  __$ConsultaVersionResumenResponseCopyWithImpl(this._self, this._then);

  final _ConsultaVersionResumenResponse _self;
  final $Res Function(_ConsultaVersionResumenResponse) _then;

/// Create a copy of ConsultaVersionResumenResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? numero = null,Object? autorKeycloakId = freezed,Object? creadaEn = freezed,Object? camposCambiados = null,}) {
  return _then(_ConsultaVersionResumenResponse(
numero: null == numero ? _self.numero : numero // ignore: cast_nullable_to_non_nullable
as int,autorKeycloakId: freezed == autorKeycloakId ? _self.autorKeycloakId : autorKeycloakId // ignore: cast_nullable_to_non_nullable
as String?,creadaEn: freezed == creadaEn ? _self.creadaEn : creadaEn // ignore: cast_nullable_to_non_nullable
as DateTime?,camposCambiados: null == camposCambiados ? _self._camposCambiados : camposCambiados // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
