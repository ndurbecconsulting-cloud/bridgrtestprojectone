import 'package:dio/dio.dart';

class ApiClient {
  ApiClient(this.baseUrl) : _dio = Dio(BaseOptions(baseUrl: baseUrl));
  final String baseUrl;
  final Dio _dio;

  Future<Response<T>> get<T>(String path, {Map<String, dynamic>? query}) =>
      _dio.get(path, queryParameters: query);
  Future<Response<T>> post<T>(String path, {Object? data}) =>
      _dio.post(path, data: data);
}
