"""Entry point: prints a greeting."""

from app.greeting import greet


def main() -> None:
    print(greet("Buck2"))


if __name__ == "__main__":
    main()
