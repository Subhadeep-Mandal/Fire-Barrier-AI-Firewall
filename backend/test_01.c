#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define BUFFER 4096

// EICAR antivirus test signature (SAFE)
const char *EICAR =
"X5O!P%@AP[4\\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*";

// Suspicious keywords (SIMULATION ONLY)
const char *patterns[] = {
    "eval(",
    "powershell",
    "CreateRemoteThread",
    "cmd.exe",
    "wget",
    "curl",
    "base64",
    NULL
};

// Check for suspicious double extensions
int has_double_extension(const char *filename)
{
    const char *last = strrchr(filename, '.');
    if (!last) return 0;

    const char *second = strrchr(filename, '.');
    int dotCount = 0;
    for (int i = 0; filename[i]; i++)
        if (filename[i] == '.') dotCount++;

    return (dotCount >= 2);
}

// Scan file content
int scan_file(const char *filename)
{
    FILE *file = fopen(filename, "rb");
    if (!file)
    {
        printf("❌ Could not open file: %s\n", filename);
        return -1;
    }

    char buffer[BUFFER];
    int infected = 0;

    while (fgets(buffer, BUFFER, file))
    {
        // Check EICAR signature
        if (strstr(buffer, EICAR))
        {
            printf("🚨 EICAR test virus detected!\n");
            infected = 1;
            break;
        }

        // Check suspicious patterns
        for (int i = 0; patterns[i] != NULL; i++)
        {
            if (strstr(buffer, patterns[i]))
            {
                printf("⚠️ Suspicious pattern detected: %s\n", patterns[i]);
                infected = 1;
                break;
            }
        }

        if (infected) break;
    }

    fclose(file);

    return infected;
}

int main(int argc, char *argv[])
{
    if (argc != 2)
    {
        printf("Usage:\n");
        printf("  virus_scanner <file_to_scan>\n");
        return 0;
    }

    const char *filename = argv[1];

    printf("\n🔍 Scanning file: %s\n", filename);

    // Extension check
    if (has_double_extension(filename))
    {
        printf("⚠️ Warning: Double file extension detected!\n");
    }

    // Content scan
    int result = scan_file(filename);

    if (result == 1)
    {
        printf("\n❗ RESULT: FILE IS SUSPICIOUS / MALICIOUS\n");
    }
    else if (result == 0)
    {
        printf("\n✅ RESULT: FILE IS CLEAN\n");
    }

    return 0;
}
