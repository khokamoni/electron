/// A discriminated union for fallible operations, replacing scattered
/// `debugPrint`-only error swallowing with explicit success/failure handling.
///
/// Usage:
///   final Result<void> result = await sendMessage(...);
///   result.when(
///     success: (_) => // ...
///     failure: (e) => showError(e),
///   );
sealed class Result<T> {
  const Result();

  /// Runs [onSuccess] with the value when this is a [Success], or [onFailure]
  /// with the error when this is a [Failure], returning a common [R].
  R when<R>({
    required R Function(T value) onSuccess,
    required R Function(Object error, StackTrace? stackTrace) onFailure,
  }) {
    if (this is Success<T>) {
      return onSuccess((this as Success<T>).value);
    }
    return onFailure((this as Failure<T>).error, (this as Failure<T>).stackTrace);
  }

  /// True when this is a [Success].
  bool get isSuccess => this is Success<T>;

  /// True when this is a [Failure].
  bool get isFailure => this is Failure<T>;
}

/// An operation that completed successfully with [value].
final class Success<T> extends Result<T> {
  final T value;
  const Success(this.value);
}

/// An operation that failed with [error] and an optional [stackTrace].
final class Failure<T> extends Result<T> {
  final Object error;
  final StackTrace? stackTrace;
  const Failure(this.error, [this.stackTrace]);
}

/// Extension that makes converting Future results concise.
extension ResultFutureExt<T> on Future<Result<T>> {
  /// Maps the success value, propagating failures unchanged.
  Future<Result<R>> mapSuccess<R>(R Function(T) transform) async {
    final result = await this;
    return result.when(
      success: (value) => Success(transform(value)),
      failure: (error, stack) => Failure(error, stack),
    );
  }
}

/// Captures a [Future]'s outcome into a [Result], turning any exception into
/// a [Failure] instead of throwing. Use at service boundaries.
Future<Result<T>> safeFuture<T>(Future<T> Function() action) async {
  try {
    final value = await action();
    return Success(value);
  } catch (error, stackTrace) {
    return Failure(error, stackTrace);
  }
}
