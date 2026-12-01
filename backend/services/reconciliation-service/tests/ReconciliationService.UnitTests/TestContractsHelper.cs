using System.Text.Json;
using Json.Schema;

namespace ReconciliationService.UnitTests;

internal static class TestContractsHelper
{
    public static string FindContractsDir()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (dir is not null)
        {
            var candidate = Path.Combine(dir.FullName, "contracts");
            if (Directory.Exists(candidate))
            {
                return candidate;
            }

            dir = dir.Parent;
        }

        throw new DirectoryNotFoundException("Could not locate repository contracts/ directory.");
    }

    public static JsonDocument ReadJson(string relativePath)
    {
        var fullPath = Path.Combine(FindContractsDir(), relativePath);
        return JsonDocument.Parse(File.ReadAllText(fullPath));
    }

    public static EvaluationResults ValidateEventAgainstSchema(string schemaFileName, string jsonPayload)
    {
        var contractsDir = FindContractsDir();
        var envelopeText = File.ReadAllText(Path.Combine(contractsDir, "events", "envelope.schema.json"));
        var eventText = File.ReadAllText(Path.Combine(contractsDir, "events", schemaFileName));

        var options = new EvaluationOptions
        {
            OutputFormat = OutputFormat.List
        };
        var envelopeSchema = JsonSchema.FromText(envelopeText);
        options.SchemaRegistry.Register(new Uri("https://senhong.bank/contracts/events/envelope.schema.json"), envelopeSchema);
        var eventSchema = JsonSchema.FromText(eventText);

        using var doc = JsonDocument.Parse(jsonPayload);
        return eventSchema.Evaluate(doc.RootElement, options);
    }
}