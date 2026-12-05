sealed class RequestBody {
  const RequestBody();
}

final class JsonBody extends RequestBody {
  const JsonBody(this.value);

  final Object? value;
}

final class FormBody extends RequestBody {
  const FormBody(this.fields);

  final Map<String, String> fields;
}
