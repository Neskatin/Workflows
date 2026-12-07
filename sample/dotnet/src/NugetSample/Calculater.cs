namespace NugetSample;

public class Calculater
{
    public static double Add(double a, double b) => a + b;

    public static double Subtract(double a, double b) => a - b;

    public static double Multiply(double a, double b) => a * b;

    public static double Divide(double a, double b)
    {
        if (b == 0)
        {
            throw new DivideByZeroException("Cannot divide by zero.");
        }

        return a / b;
    }

    public static double Modulus(double a, double b)
    {
        if (b == 0)
        {
            throw new DivideByZeroException("Cannot perform modulus by zero.");
        }

        return a % b;
    }

    public static double Power(double baseNumber, double exponent) => Math.Pow(baseNumber, exponent);

    public static double SquareRoot(double a)
    {
        if (a < 0)
        {
            throw new ArgumentException("Cannot calculate square root of a negative number.", nameof(a));
        }

        return Math.Sqrt(a);
    }
}
