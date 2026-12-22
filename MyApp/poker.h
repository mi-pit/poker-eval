// Created by Michal Pitner on 22.12.2026.

#ifndef POKER_H
#define POKER_H

#include <stdbool.h>

int play_from_stdin(int argc, char **argv);

bool verify_cards(int player_count, char players_list[player_count][4], char table[10]);

void get_hand(char player[4], char table[10], int hand[6]);

/**
 *
 * @param players
 * @param hands
 * @return returning 0 => draw, else the position of the player
 */
int get_winner(int players, int hands[players][6]);

#endif //POKER_H
