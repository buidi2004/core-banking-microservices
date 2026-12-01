package com.fintech.ekyc.config;

import org.springframework.amqp.core.Binding;
import org.springframework.amqp.core.BindingBuilder;
import org.springframework.amqp.core.DirectExchange;
import org.springframework.amqp.core.Queue;
import org.springframework.amqp.core.QueueBuilder;
import org.springframework.amqp.support.converter.Jackson2JsonMessageConverter;
import org.springframework.amqp.support.converter.MessageConverter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class RabbitMqConfig {

    @Bean
    public DirectExchange ekycJobsExchange(EkycProperties props) {
        return new DirectExchange(props.getRabbitmq().getExchange(), true, false);
    }

    @Bean
    public Queue ekycJobsQueue(EkycProperties props) {
        return QueueBuilder.durable(props.getRabbitmq().getQueue())
                .withArgument("x-dead-letter-exchange", "")
                .withArgument("x-dead-letter-routing-key", props.getRabbitmq().getDlq())
                .build();
    }

    @Bean
    public Queue ekycJobsDlq(EkycProperties props) {
        return QueueBuilder.durable(props.getRabbitmq().getDlq()).build();
    }

    @Bean
    public Binding ekycJobsBinding(Queue ekycJobsQueue, DirectExchange ekycJobsExchange, EkycProperties props) {
        return BindingBuilder.bind(ekycJobsQueue).to(ekycJobsExchange).with(props.getRabbitmq().getRoutingKey());
    }

    @Bean
    public MessageConverter jacksonMessageConverter() {
        return new Jackson2JsonMessageConverter();
    }
}
