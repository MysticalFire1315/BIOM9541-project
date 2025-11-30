// 25T3 BIOM9541 - Utils
// mokka_to_opensim.c
//
// This program was written by Joel Chong (z5418566) on 29/11/2025
//
// Converts a Mokka ASCII output (in CSV format) to an OpenSim readable .mot
// file.

#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define BUFSIZE 4096
#define SEPERATOR ","

#define NF_MOT 19
#define NF_FORCE 13
#define SCA_FORCE {1, 1, -1, 1, 0.001, -0.001, 0.001, 1, -1, 1, 0.001, -0.001, 0.001}
#define NF_MOMENT 7
#define SCA_MOMENT {1, -0.001, -0.001, -0.001, -0.001, -0.001, -0.001}

bool scan_line(char *line) {
    if (fgets(line, BUFSIZE, stdin)) {
        line[strcspn(line, "\r\n")] = '\0';
        return line[0] != '\0';
    } else {
        return false;
    }
}

int main(void) {
    // TODO: Scan CSV
    char line[BUFSIZE];

    // Get frame number
    scan_line(line);
    char *token = strtok(line, SEPERATOR);
    token = strtok(NULL, SEPERATOR);
    int frame_num = atoi(token);

    // Skip irrelevant headers
    for (int i = 0; i < 7; i++) {
        scan_line(line);
    }

    // Handle force data
    double **data = malloc(sizeof(double *) * frame_num);
    double force_scaling[NF_FORCE] = SCA_FORCE;
    for (int i = 0; i < frame_num; i++) {
        double force_data[NF_FORCE];

        // Scan and scale
        scan_line(line);
        token = strtok(line, SEPERATOR);
        for (int j = 0; token != NULL; j++) {
            force_data[j] = atof(token) * force_scaling[j];
            token = strtok(NULL, SEPERATOR);
        }

        // Save for output
        data[i] = malloc(sizeof(double) * NF_MOT);
        data[i][0] = force_data[0];
        data[i][1] = force_data[1];
        data[i][2] = force_data[3];
        data[i][3] = force_data[2];
        data[i][4] = force_data[4];
        data[i][5] = force_data[6];
        data[i][6] = force_data[5];
        data[i][10] = force_data[7];
        data[i][11] = force_data[9];
        data[i][12] = force_data[8];
        data[i][13] = force_data[10];
        data[i][14] = force_data[12];
        data[i][15] = force_data[11];
    }

    // Skip irrelevant headers
    for (int i = 0; i < 3; i++) {
        scan_line(line);
    }

    // Handle moment data
    double moment_scaling[NF_MOMENT] = SCA_MOMENT;
    int i = 0;
    while (i < frame_num && scan_line(line)) {
        double moment_data[NF_MOMENT];
        token = strtok(line, SEPERATOR);

        if (atof(token) != data[i][0]) {
            continue;
        }

        // Scale
        for (int j = 0; token != NULL; j++) {
            moment_data[j] = atof(token) * moment_scaling[j];
            token = strtok(NULL, SEPERATOR);
        }

        // Save for output
        data[i][7] = moment_data[1];
        data[i][8] = moment_data[3];
        data[i][9] = moment_data[2];
        data[i][16] = moment_data[4];
        data[i][17] = moment_data[6];
        data[i][18] = moment_data[5];
        i++;
    }

    // Write output
    printf(
        "output.mot\n"
        "version=1\n"
        "nRows=%d\n"
        "nColumns=19\n"
        "inDegrees=yes\n"
        "endheader\n"
        "time\t"
        "left_ground_force_vx\t"
        "left_ground_force_vy\t"
        "left_ground_force_vz\t"
        "left_ground_force_px\t"
        "left_ground_force_py\t"
        "left_ground_force_pz\t"
        "left_ground_torque_x\t"
        "left_ground_torque_y\t"
        "left_ground_torque_z\t"
        "right_ground_force_vx\t"
        "right_ground_force_vy\t"
        "right_ground_force_vz\t"
        "right_ground_force_px\t"
        "right_ground_force_py\t"
        "right_ground_force_pz\t"
        "right_ground_torque_x\t"
        "right_ground_torque_y\t"
        "right_ground_torque_z\n",
        frame_num
    );
    for (i = 0; i < frame_num; i++) {
        printf("%.5lf", data[i][0]);
        for (int j = 1; j < NF_MOT; j++) {
            printf("\t%0.5lf", data[i][j]);
        }
        printf("\n");
    }

    return 0;
}