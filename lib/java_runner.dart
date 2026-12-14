import 'dart:async';
import 'dart:convert';
import 'dart:io';

abstract interface class JavaRunner {
  Future<JavaRunResult> run(String source, {String stdin = ''});
}

class JavaRunResult {
  const JavaRunResult({
    required this.status,
    this.stdout = '',
    this.stderr = '',
    this.compilerOutput = '',
    this.executionSeconds,
  });

  final int status;
  final String stdout;
  final String stderr;
  final String compilerOutput;
  final double? executionSeconds;

  String get summary => switch (status) {
    3 => 'Execução concluída',
    5 => 'Tempo limite do programa',
    6 => 'Erro de compilação',
    13 => 'Falha no servidor de execução',
    _ => 'Execução interrompida',
  };
}

class JavaRunException implements Exception {
  const JavaRunException(this.message);
  final String message;
}

class Judge0JavaRunner implements JavaRunner {
  const Judge0JavaRunner({
    this.endpoint = const String.fromEnvironment(
      'JAVA_PLAYGROUND_ENDPOINT',
      defaultValue: 'https://ce.judge0.com',
    ),
    this.languageId = const int.fromEnvironment(
      'JAVA_PLAYGROUND_LANGUAGE_ID',
      defaultValue: 91,
    ),
    this.javaVersion = const String.fromEnvironment(
      'JAVA_PLAYGROUND_VERSION',
      defaultValue: '17',
    ),
  });

  final String endpoint;
  final int languageId;
  final String javaVersion;

  @override
  Future<JavaRunResult> run(String source, {String stdin = ''}) async {
    if (source.trim().isEmpty) {
      throw const JavaRunException('Escreva um programa antes de executar.');
    }
    final code = utf8.encode(source);
    final input = utf8.encode(stdin);
    if (code.length > 32768 || input.length > 8192) {
      throw const JavaRunException(
        'O limite é 32 KiB de código e 8 KiB de entrada.',
      );
    }
    final base = Uri.tryParse(endpoint);
    if (base == null ||
        base.scheme != 'https' ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty) {
      throw const JavaRunException(
        'O serviço precisa de um endereço HTTPS válido.',
      );
    }

    const timeout = Duration(seconds: 10);
    final client = HttpClient()..connectionTimeout = timeout;
    final stopwatch = Stopwatch()..start();
    try {
      return await _submit(
        client,
        base,
        code,
        input,
        stopwatch,
        timeout,
      ).timeout(timeout);
    } on TimeoutException {
      throw const JavaRunException(
        'O serviço levou mais de 10 segundos. Seu código continua salvo.',
      );
    } on SocketException {
      throw const JavaRunException(
        'Sem conexão com o compilador. Você pode continuar editando offline.',
      );
    } on HandshakeException {
      throw const JavaRunException(
        'Não foi possível conectar com segurança ao compilador.',
      );
    } on HttpException {
      throw const JavaRunException(
        'A conexão com o compilador foi interrompida.',
      );
    } on FormatException {
      throw const JavaRunException(
        'O compilador devolveu uma resposta inválida.',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<JavaRunResult> _submit(
    HttpClient client,
    Uri base,
    List<int> code,
    List<int> input,
    Stopwatch clock,
    Duration timeout,
  ) async {
    final path = [
      ...base.pathSegments.where((segment) => segment.isNotEmpty),
      'submissions',
    ];
    final created = await _request(
      client,
      base.replace(
        pathSegments: path,
        queryParameters: {'base64_encoded': 'true', 'wait': 'false'},
      ),
      body: {
        'language_id': languageId,
        'source_code': base64Encode(code),
        'stdin': base64Encode(input),
        'enable_network': false,
      },
    );
    final token = created['token'];
    if (token is! String || token.isEmpty) {
      throw const FormatException('Submissão sem token');
    }
    final resultUri = base.replace(
      pathSegments: [...path, token],
      queryParameters: {
        'base64_encoded': 'true',
        'fields': 'status,stdout,stderr,compile_output,time,message',
      },
    );
    while (clock.elapsed < timeout) {
      final result = await _request(client, resultUri);
      final statusInfo = result['status'];
      final status = statusInfo is Map ? statusInfo['id'] : null;
      if (status is! int) throw const FormatException('Submissão sem status');
      if (status > 2) {
        return JavaRunResult(
          status: status,
          stdout: _text(result['stdout']),
          stderr: [
            _text(result['stderr']),
            if (status == 13) _text(result['message']),
          ].where((value) => value.isNotEmpty).join('\n'),
          compilerOutput: _text(result['compile_output']),
          executionSeconds: double.tryParse('${result['time'] ?? ''}'),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    throw TimeoutException('A fila ainda está processando a execução');
  }

  Future<Map<String, dynamic>> _request(
    HttpClient client,
    Uri uri, {
    Map<String, Object>? body,
  }) async {
    final request = body == null
        ? await client.getUrl(uri)
        : await client.postUrl(uri);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
    }
    final response = await request.close();
    if (response.statusCode < 200 || response.statusCode > 299) {
      throw JavaRunException(switch (response.statusCode) {
        401 || 403 => 'O serviço de execução recusou o acesso.',
        429 || 503 => 'O compilador está ocupado. Tente de novo em instantes.',
        _ =>
          'O serviço de execução está indisponível (HTTP ${response.statusCode}).',
      });
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 262144) {
        throw const JavaRunException('A saída é grande demais para o console.');
      }
      bytes.addAll(chunk);
    }
    final result = jsonDecode(utf8.decode(bytes));
    if (result is! Map<String, dynamic>) {
      throw const FormatException('Resposta sem objeto');
    }
    return result;
  }

  String _text(Object? value) {
    if (value is! String || value.isEmpty) return '';
    return utf8.decode(base64Decode(value.trim()), allowMalformed: true);
  }
}
