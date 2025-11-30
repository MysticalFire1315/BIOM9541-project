#!/usr/bin/env python3

import logging
import sys
import csv
import numpy as np

def parse_csv(csv_path):
    logging.info("Parsing csv...")
    with open(csv_path) as f:
        reader = csv.reader(f)
        frame_number = int(next(reader)[1])

        # Skip irrelevant headers
        for i in range(7):
            next(reader)

        force_data = [np.array(next(reader), dtype=np.float64) for i in range(frame_number)]
        logging.debug(f"force_data[0] -> {force_data[0]}")
        logging.debug(f"force_data[-1] -> {force_data[-1]}")

        # Skip irrelevant headers
        for i in range(3):
            next(reader)

        moment_data = [np.array(row, dtype=np.float64) for row in reader][:-2]
        print(len(force_data), len(moment_data))
        logging.debug(f"moment_data[0] -> {moment_data[0]}")
        logging.debug(f"moment_data[-1] -> {moment_data[-1]}")

    return force_data, moment_data


def scale(force, moment):
    logging.info("Scaling raw data...")
    # Scale force data
    force_scaling = [1, 1, -1, 1, 0.001, -0.001, 0.001, 1, -1, 1, 0.001, -0.001, 0.001]
    for i in range(0, len(force)):
        force[i] = np.multiply(force[i], force_scaling)

    logging.debug(f"force[0] -> {force[0]}")
    logging.debug(f"force[-1] -> {force[-1]}")

    # Scale moment data
    moment_scaling = [1, -0.001, -0.001, -0.001, -0.001, -0.001, -0.001]
    for i in range(0, len(moment)):
        moment[i] = np.multiply(moment[i], moment_scaling)

    logging.debug(f"moment[0] -> {moment[0]}")
    logging.debug(f"moment[-1] -> {moment[-1]}")


def merge_data(force, moment):
    logging.info("Merging force and moment data...")
    moment_idx = 0
    output = []


    for force_row in force:
        time = force_row[0]
        # Find matching row in moments
        while (moment_idx < len(moment) and moment[moment_idx][0] != time):
            moment_idx += 1

        output.append(np.array([
            time,
            force_row[1], force_row[3], force_row[2],
            force_row[4], force_row[6], force_row[5],
            moment[moment_idx][1], moment[moment_idx][3], moment[moment_idx][2],
            force_row[7], force_row[9], force_row[8],
            force_row[10], force_row[12], force_row[11],
            moment[moment_idx][4], moment[moment_idx][6], moment[moment_idx][5]
        ]))

    logging.debug(output[0])

    return output


def write_mot(mot_path, data):
    logging.info("Writing .mot file...")

    with open(mot_path, "w") as f:
        # Headers
        f.write(f"{mot_path}\n")
        f.write("version=1\n")
        f.write(f"nRows={len(data)}\n")
        f.write(f"nColumns={len(data[0])}\n")
        f.write("inDegrees=yes\n")
        f.write("endheader\n")

        # Table headers
        table_headers = [
            "time",
            "left_ground_force_vx", "left_ground_force_vy", "left_ground_force_vz",
            "left_ground_force_px", "left_ground_force_py", "left_ground_force_pz",
            "left_ground_torque_x", "left_ground_torque_y", "left_ground_torque_z",
            "right_ground_force_vx", "right_ground_force_vy", "right_ground_force_vz",
            "right_ground_force_px", "right_ground_force_py", "right_ground_force_pz",
            "right_ground_torque_x", "right_ground_torque_y", "right_ground_torque_z"
        ]
        f.write("\t".join(table_headers) + "\n")

        # Table data
        for row in data:
            f.write("\t".join([f"{x:.5f}".rstrip('0').rstrip('.') for x in row.tolist()]) + "\n")


def main():
    if len(sys.argv) != 3:
        print("Usage: csv_to_mot.py input.csv output.mot")
        sys.exit(1)

    csv_path = sys.argv[1]
    mot_path = sys.argv[2]

    force, moment = parse_csv(csv_path)
    scale(force, moment)
    merged = merge_data(force, moment)
    write_mot(mot_path, merged)


if __name__ == "__main__":
    logging.basicConfig(level=logging.DEBUG)
    main()