#include <corecrt.h>
#include <stdio.h>
#include <stdbool.h>

int str_len(const char* str) {
    if (str == NULL) return 0;
    int i = 0;
    while (str[i] != '\0') {
        i++;
    }
    return i;
}

bool equal_str(const char* str1, const char* str2) {
    if (str1 == NULL || str2 == NULL) return false;

    int len1 = str_len(str1);
    int len2 = str_len(str2);

    if (len1 != len2) {
        return false;
    }

    for (int i = 0; i < len1; i++) {
        if (str1[i] != str2[i]) {
            return false;
        }
    }

    return true;
}

int main(int argc, char** argv) {
    char* projects_dir = argv[1];
    char* action = argv[2];
    char* file_dir = argv[3];
    char* source = argv[4];

    FILE *fp;
    if (equal_str(action, "w")) {
        errno_t err = fopen_s(&fp, projects_dir, "w");

        if (err != 0 || fp == NULL) {
            perror("Failed to open file");
            return 1;
        }

        fprintf(fp, "--#%s\n%s", file_dir, source);

        fclose(fp);

        printf("Done with script.");
    }

    return 0;
}
