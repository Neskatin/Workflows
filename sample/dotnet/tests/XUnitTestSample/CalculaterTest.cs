using JetBrains.Annotations;
using NugetSample;

namespace XUnitTestSample;

[TestSubject(typeof(Calculater))]
public class CalculaterTest
{
    // -------------------- Add --------------------

    [Fact]
    public void Add_TwoPositiveNumbers_ReturnsSum()
    {
        var result = Calculater.Add(2, 3);
        Assert.Equal(5, result);
    }

    [Fact]
    public void Add_NegativeNumbers_ReturnsSum()
    {
        var result = Calculater.Add(-2, -3);
        Assert.Equal(-5, result);
    }

    [Fact]
    public void Add_ZeroAndNumber_ReturnsNumber()
    {
        var result = Calculater.Add(0, 7);
        Assert.Equal(7, result);
    }

    // -------------------- Subtract --------------------

    [Fact]
    public void Subtract_TwoNumbers_ReturnsDifference()
    {
        var result = Calculater.Subtract(10, 4);
        Assert.Equal(6, result);
    }

    [Fact]
    public void Subtract_ResultIsNegative_ReturnsNegative()
    {
        var result = Calculater.Subtract(3, 10);
        Assert.Equal(-7, result);
    }

    // -------------------- Multiply --------------------

    [Fact]
    public void Multiply_TwoNumbers_ReturnsProduct()
    {
        var result = Calculater.Multiply(3, 4);
        Assert.Equal(12, result);
    }

    [Fact]
    public void Multiply_ByZero_ReturnsZero()
    {
        var result = Calculater.Multiply(5, 0);
        Assert.Equal(0, result);
    }

    [Fact]
    public void Multiply_NegativeNumbers_ReturnsPositive()
    {
        var result = Calculater.Multiply(-3, -4);
        Assert.Equal(12, result);
    }

    // -------------------- Divide --------------------

    [Fact]
    public void Divide_TwoNumbers_ReturnsQuotient()
    {
        var result = Calculater.Divide(10, 2);
        Assert.Equal(5, result);
    }

    [Fact]
    public void Divide_ByZero_ThrowsDivideByZeroException()
    {
        Assert.Throws<DivideByZeroException>(() => Calculater.Divide(10, 0));
    }

    [Fact]
    public void Divide_ResultIsDecimal_ReturnsDecimal()
    {
        var result = Calculater.Divide(7, 2);
        Assert.Equal(3.5, result);
    }

    // -------------------- Modulus --------------------

    [Fact]
    public void Modulus_TwoNumbers_ReturnsRemainder()
    {
        var result = Calculater.Modulus(10, 3);
        Assert.Equal(1, result);
    }

    [Fact]
    public void Modulus_ByZero_ThrowsDivideByZeroException()
    {
        Assert.Throws<DivideByZeroException>(() => Calculater.Modulus(10, 0));
    }

    [Fact]
    public void Modulus_EvenlyDivisible_ReturnsZero()
    {
        var result = Calculater.Modulus(10, 5);
        Assert.Equal(0, result);
    }

    // -------------------- Power --------------------

    [Fact]
    public void Power_PositiveExponent_ReturnsResult()
    {
        var result = Calculater.Power(2, 3);
        Assert.Equal(8, result);
    }

    [Fact]
    public void Power_ZeroExponent_ReturnsOne()
    {
        var result = Calculater.Power(5, 0);
        Assert.Equal(1, result);
    }

    [Fact]
    public void Power_NegativeExponent_ReturnsFraction()
    {
        var result = Calculater.Power(2, -1);
        Assert.Equal(0.5, result);
    }

    // -------------------- SquareRoot --------------------

    [Fact]
    public void SquareRoot_PositiveNumber_ReturnsRoot()
    {
        var result = Calculater.SquareRoot(25);
        Assert.Equal(5, result);
    }

    [Fact]
    public void SquareRoot_Zero_ReturnsZero()
    {
        var result = Calculater.SquareRoot(0);
        Assert.Equal(0, result);
    }

    [Fact]
    public void SquareRoot_NegativeNumber_ThrowsArgumentException()
    {
        Assert.Throws<ArgumentException>(() => Calculater.SquareRoot(-4));
    }

    [Fact]
    public void SquareRoot_NonPerfectSquare_ReturnsDecimal()
    {
        var result = Calculater.SquareRoot(2);
        Assert.Equal(Math.Sqrt(2), result);
    }
}
