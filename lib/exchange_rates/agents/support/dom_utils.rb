# frozen_string_literal: true

require "ox"

module ExchangeRates
  module Agents
    module Support
      # Utility helpers for navigating Ox DOM trees.
      module DOMUtils
        private

        def text_content(node)
          case node
          when Ox::Element
            node.nodes.map { |child| text_content(child) }.join
          when String
            node
          else
            ""
          end
        end

        def element_named?(node, name)
          node.is_a?(Ox::Element) && node.name.to_s == name.to_s
        end

        def css_class?(node, class_name)
          return false unless node.is_a?(Ox::Element)

          classes = node[:class]
          return false unless classes

          classes.split(/\s+/).include?(class_name)
        end

        def dom_root(node)
          node.respond_to?(:root) ? node.root : node
        end

        def each_element(node)
          return enum_for(__method__, node) unless block_given?

          stack = Array(node)
          until stack.empty?
            current = stack.pop
            next unless current.is_a?(Ox::Element)

            yield current
            current.nodes.reverse_each do |child|
              stack << child if child.is_a?(Ox::Element)
            end
          end
        end

        def find_element(node, tag: nil, id: nil, class_name: nil)
          each_element(node).find do |element|
            next false unless element_matches_filters?(element, tag:, id:, class_name:)

            block_given? ? yield(element) : true
          end
        end

        def element_matches_filters?(element, tag:, id:, class_name:)
          return false if tag && !element_named?(element, tag)
          return false if id && element[:id].to_s != id
          return false if class_name && !css_class?(element, class_name)

          true
        end
      end
    end
  end
end
